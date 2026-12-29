import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class _Runner implements ProcessRunner {
  _Runner(this.answers);
  final Map<String, String> answers;

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    final String? a = answers[arguments.last];
    return a == null ? const ProcessOutput(1, '') : ProcessOutput(0, '$a\n');
  }
}

int gib(int n) => n * bytesPerGiB;

void main() {
  group('defaultJobs', () {
    test('caps 6 jobs to 4 on a 16 GiB machine with 6 usable cores', () {
      expect(defaultJobs(6, memoryBytes: gib(16)), 3);
      expect(defaultJobs(12, memoryBytes: gib(16)), 4);
    });

    test('leaves 16 cores with 32 GiB at 8 jobs', () {
      expect(defaultJobs(16, memoryBytes: gib(32)), 8);
    });

    test('keeps the cores rule when memory is unknown', () {
      expect(defaultJobs(12), 6);
      expect(defaultJobs(1), 1);
    });

    test('never goes below one job', () {
      expect(defaultJobs(16, memoryBytes: gib(4)), 1);
      expect(defaultJobs(16, memoryBytes: gib(2)), 1);
    });
  });

  group('probeMachine', () {
    Future<MachineResources> mac(Map<String, String> answers) => probeMachine(
      runner: _Runner(answers),
      workingDirectory: '.',
      fallbackCores: 12,
      operatingSystem: 'macos',
    );

    test('counts every level but the last on macOS', () async {
      final MachineResources m = await mac(<String, String>{
        'hw.memsize': '${gib(16)}',
        'hw.nperflevels': '2',
        'hw.perflevel0.physicalcpu': '6',
        'hw.perflevel1.physicalcpu': '6',
      });
      expect(m.cores, 6);
      expect(m.memoryBytes, gib(16));
      final MachineResources three = await mac(<String, String>{
        'hw.nperflevels': '3',
        'hw.perflevel0.physicalcpu': '2',
        'hw.perflevel1.physicalcpu': '4',
        'hw.perflevel2.physicalcpu': '6',
      });
      expect(three.cores, 6);
    });

    test('falls back to the processor count on any error', () async {
      final MachineResources m = await mac(<String, String>{});
      expect(m.cores, 12);
      expect(m.memoryBytes, isNull);
    });

    test('reads MemTotal and MemAvailable on Linux', () async {
      final MachineResources l = await probeMachine(
        runner: _Runner(<String, String>{}),
        workingDirectory: '.',
        fallbackCores: 16,
        operatingSystem: 'linux',
        readFile: (String _) async =>
            'MemTotal:       32768000 kB\nMemFree: 1000 kB\n'
            'MemAvailable:   20480000 kB\n',
      );
      expect(l.cores, 16);
      expect(l.memoryBytes, 32768000 * 1024);
      expect(l.availableBytes, 20480000 * 1024);
    });

    test('reads the lesser of free RAM and free commit on Windows', () async {
      Future<MachineResources> win(WindowsMemory? m) => probeMachine(
        runner: _Runner(<String, String>{}),
        workingDirectory: '.',
        fallbackCores: 20,
        operatingSystem: 'windows',
        windowsMemory: () => m,
      );
      final MachineResources w = await win(
        WindowsMemory(
          totalPhys: gib(12),
          availPhys: gib(7),
          availCommit: gib(5),
        ),
      );
      expect(w.cores, 20);
      expect(w.memoryBytes, gib(12));
      expect(w.availableBytes, gib(5));
      final MachineResources none = await win(null);
      expect(none.memoryBytes, isNull);
      expect(none.availableBytes, isNull);
    });

    test('availableMemory re-reads the live figure, null on macOS', () async {
      expect(
        await availableMemory(
          operatingSystem: 'linux',
          readFile: (String _) async => 'MemAvailable: 1024 kB\n',
        ),
        1024 * 1024,
      );
      expect(
        await availableMemory(
          operatingSystem: 'windows',
          windowsMemory: () => WindowsMemory(
            totalPhys: gib(12),
            availPhys: gib(3),
            availCommit: gib(4),
          ),
        ),
        gib(3),
      );
      expect(await availableMemory(operatingSystem: 'macos'), isNull);
    });
  });

  group('testBudget', () {
    test('keeps cores / 2 jobs at concurrency 2 when memory is unknown', () {
      expect(testBudget(16), const TestBudget(jobs: 8, concurrency: 2));
      expect(testBudget(1), const TestBudget(jobs: 1, concurrency: 1));
    });

    test('matches the old caps on the Linux and macOS machines', () {
      expect(
        testBudget(16, memoryBytes: gib(32), availableBytes: gib(26)),
        const TestBudget(jobs: 8, concurrency: 2),
      );
      expect(
        testBudget(6, memoryBytes: gib(16)),
        const TestBudget(jobs: 3, concurrency: 2),
      );
    });

    test('sizes 20 logical cores with 7 GiB free to what fits', () {
      final TestBudget b = testBudget(
        20,
        memoryBytes: gib(12),
        availableBytes: gib(7),
      );
      expect(b, const TestBudget(jobs: 2, concurrency: 3));
      expect(b.jobs * jobGiB(b.concurrency), lessThanOrEqualTo(5));
    });

    test('prefers available memory to total when both are known', () {
      expect(
        testBudget(16, memoryBytes: gib(32), availableBytes: gib(4)),
        const TestBudget(jobs: 1, concurrency: 2),
      );
    });

    test('never goes below one job at concurrency one', () {
      expect(
        testBudget(16, availableBytes: gib(1)),
        const TestBudget(jobs: 1, concurrency: 1),
      );
    });

    test('--jobs alone keeps the job count and shrinks concurrency to fit', () {
      expect(
        testBudget(20, availableBytes: gib(9), jobs: 2),
        const TestBudget(jobs: 2, concurrency: 6),
      );
      expect(
        testBudget(16, jobs: 2),
        const TestBudget(jobs: 2, concurrency: 8),
      );
      expect(testBudget(8, jobs: 4), const TestBudget(jobs: 4, concurrency: 2));
    });

    test('--concurrency alone picks the jobs that fit', () {
      expect(
        testBudget(20, availableBytes: gib(7), concurrency: 6),
        const TestBudget(jobs: 1, concurrency: 6),
      );
    });

    test('--jobs and --concurrency together win outright', () {
      expect(
        testBudget(20, availableBytes: gib(1), jobs: 5, concurrency: 5),
        const TestBudget(jobs: 5, concurrency: 5),
      );
    });

    test('--jobs drops concurrency to one when no tester count fits', () {
      expect(
        testBudget(20, availableBytes: gib(3), jobs: 2),
        const TestBudget(jobs: 2, concurrency: 1),
      );
    });

    test('--concurrency alone keeps the most jobs that fit', () {
      expect(
        testBudget(16, memoryBytes: gib(8), concurrency: 2),
        const TestBudget(jobs: 2, concurrency: 2),
      );
      expect(
        testBudget(16, concurrency: 2),
        const TestBudget(jobs: 8, concurrency: 2),
      );
    });

    test('--concurrency falls back to one job when none fits', () {
      expect(
        testBudget(16, availableBytes: gib(1), concurrency: 4),
        const TestBudget(jobs: 1, concurrency: 4),
      );
      expect(
        testBudget(2, concurrency: 4),
        const TestBudget(jobs: 1, concurrency: 4),
      );
    });

    test('the default never picks a second tester for several jobs', () {
      expect(
        testBudget(8, availableBytes: 5905580032),
        const TestBudget(jobs: 1, concurrency: 4),
      );
    });

    test('the default caps concurrency at four per package', () {
      expect(
        testBudget(20, memoryBytes: gib(7)),
        const TestBudget(jobs: 1, concurrency: 4),
      );
    });
  });
}
