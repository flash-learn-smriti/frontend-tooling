import 'dart:io';

import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class _RecordingFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

class _Runner implements ProcessRunner {
  _Runner(this.answers, {this.throws = false});
  final Map<String, ProcessOutput> answers;
  final bool throws;

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    if (throws) {
      throw StateError('no sysctl');
    }
    return answers[arguments.last] ?? const ProcessOutput(1, '');
  }
}

ProcessOutput ok(String value) => ProcessOutput(0, '$value\n');

int gib(int n) => n * bytesPerGiB;

void main() {
  group('probeMachine on macOS', () {
    Future<MachineResources> mac(
      Map<String, ProcessOutput> answers, {
      bool throws = false,
    }) => probeMachine(
      runner: _Runner(answers, throws: throws),
      workingDirectory: '.',
      fallbackCores: 12,
      operatingSystem: 'macos',
    );

    test('keeps the processor count with a single performance level', () async {
      final MachineResources m = await mac(<String, ProcessOutput>{
        'hw.memsize': ok('${gib(8)}'),
        'hw.nperflevels': ok('1'),
        'hw.perflevel0.physicalcpu': ok('6'),
      });
      expect(m.cores, 12);
      expect(m.memoryBytes, gib(8));
      expect(m.availableBytes, isNull);
    });

    test(
      'adds the performance levels but not the last, efficiency, level',
      () async {
        final MachineResources m = await mac(<String, ProcessOutput>{
          'hw.nperflevels': ok('3'),
          'hw.perflevel0.physicalcpu': ok('4'),
          'hw.perflevel1.physicalcpu': ok('2'),
          'hw.perflevel2.physicalcpu': ok('6'),
        });
        expect(m.cores, 6);
      },
    );

    test(
      'falls back to the processor count when one level is unreadable',
      () async {
        final MachineResources m = await mac(<String, ProcessOutput>{
          'hw.nperflevels': ok('3'),
          'hw.perflevel0.physicalcpu': ok('2'),
        });
        expect(m.cores, 12);
      },
    );

    test('drops only the memory figure when it is not a number', () async {
      final MachineResources m = await mac(<String, ProcessOutput>{
        'hw.memsize': ok('lots'),
        'hw.nperflevels': ok('2'),
        'hw.perflevel0.physicalcpu': ok('4'),
      });
      expect(m.cores, 4);
      expect(m.memoryBytes, isNull);
    });

    test('ignores a sysctl that exits non-zero', () async {
      final MachineResources m = await mac(<String, ProcessOutput>{
        'hw.memsize': const ProcessOutput(1, '8589934592'),
        'hw.nperflevels': const ProcessOutput(1, '2'),
      });
      expect(m.cores, 12);
      expect(m.memoryBytes, isNull);
    });

    test(
      'a runner that throws leaves the fallback cores and no memory',
      () async {
        final MachineResources m = await mac(
          <String, ProcessOutput>{},
          throws: true,
        );
        expect(m.cores, 12);
        expect(m.memoryBytes, isNull);
      },
    );
  });

  group('probeMachine on Linux', () {
    test(
      'falls back to the processor count when meminfo cannot be read',
      () async {
        final MachineResources l = await probeMachine(
          runner: _Runner(<String, ProcessOutput>{}),
          workingDirectory: '.',
          fallbackCores: 8,
          operatingSystem: 'linux',
          readFile: (String _) async => throw StateError('no /proc'),
        );
        expect(l.cores, 8);
        expect(l.memoryBytes, isNull);
        expect(l.availableBytes, isNull);
      },
    );

    test('reports total memory alone when MemAvailable is missing', () async {
      final MachineResources l = await probeMachine(
        runner: _Runner(<String, ProcessOutput>{}),
        workingDirectory: '.',
        fallbackCores: 8,
        operatingSystem: 'linux',
        readFile: (String _) async => 'MemTotal: 2048 kB\n',
      );
      expect(l.memoryBytes, 2048 * 1024);
      expect(l.availableBytes, isNull);
    });
  });

  test('probeMachine on an unknown system reads no memory', () async {
    final MachineResources m = await probeMachine(
      runner: _Runner(<String, ProcessOutput>{}),
      workingDirectory: '.',
      fallbackCores: 4,
      operatingSystem: 'freebsd',
      windowsMemory: () => WindowsMemory(
        totalPhys: gib(12),
        availPhys: gib(7),
        availCommit: gib(5),
      ),
    );
    expect(m.cores, 4);
    expect(m.memoryBytes, isNull);
    expect(m.availableBytes, isNull);
  });

  test('availableMemory is null when meminfo cannot be read', () async {
    expect(
      await availableMemory(
        operatingSystem: 'linux',
        readFile: (String _) async => throw StateError('no /proc'),
      ),
      isNull,
    );
  });

  test('availableMemory is null when Windows reports nothing', () async {
    expect(
      await availableMemory(
        operatingSystem: 'windows',
        windowsMemory: () => null,
      ),
      isNull,
    );
  });

  test(
    'probeMachine on Linux reads meminfo through the given HostFiles',
    () async {
      final _RecordingFiles files = _RecordingFiles();
      await probeMachine(
        runner: _Runner(const <String, ProcessOutput>{}),
        workingDirectory: '.',
        fallbackCores: 12,
        operatingSystem: 'linux',
        files: files,
      );
      expect(files.paths, <String>['/proc/meminfo']);
    },
  );

  test('parseMemTotal reads only kB figures under the exact key', () {
    expect(parseMemTotal('MemTotal:    5kB\n'), 5 * 1024);
    expect(parseMemTotal('MemTotal: 100 MB\n'), isNull);
    expect(parseMemTotal('XMemTotal: 5 kB\n'), isNull);
    expect(parseMemTotal('MemFree: 5 kB\n'), isNull);
  });

  test('parseMemAvailable does not read MemTotal', () {
    expect(parseMemAvailable('MemTotal: 1 kB\n'), isNull);
    expect(parseMemAvailable('MemTotal: 1 kB\nMemAvailable: 3 kB\n'), 3 * 1024);
  });
}
