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

    test('reads MemTotal on Linux and nothing on Windows', () async {
      final MachineResources l = await probeMachine(
        runner: _Runner(<String, String>{}),
        workingDirectory: '.',
        fallbackCores: 16,
        operatingSystem: 'linux',
        readFile: (String _) async => 'MemTotal:       32768000 kB\n',
      );
      expect(l.cores, 16);
      expect(l.memoryBytes, 32768000 * 1024);
      final MachineResources w = await probeMachine(
        runner: _Runner(<String, String>{}),
        workingDirectory: '.',
        fallbackCores: 8,
        operatingSystem: 'windows',
      );
      expect(w.memoryBytes, isNull);
    });
  });
}
