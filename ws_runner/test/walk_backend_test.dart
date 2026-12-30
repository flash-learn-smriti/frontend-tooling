@TestOn('linux || mac-os')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

const String _docker = r'''#!/bin/sh
printf '%s' "$1" >> "$CALLS"
shift
for arg do printf '|%s' "$arg" >> "$CALLS"; done
printf '\n' >> "$CALLS"
case " $(tail -n 1 "$CALLS" | tr '|' ' ') " in
  *' up '*)
    if [ "${WAIT_UP:-0}" = 1 ]; then
      touch "$UP_STARTED"
      trap 'exit 1' INT TERM
      while :; do sleep 1; done
    fi
    exit "${UP_EXIT:-0}"
    ;;
  *' port '*)
    if [ "${PORT_EXIT:-0}" != 0 ]; then exit "$PORT_EXIT"; fi
    echo "${PORT_OUTPUT:-0.0.0.0:43871}"
    ;;
  *' down '*) exit "${DOWN_EXIT:-0}" ;;
esac
''';

const String _child = r'''#!/bin/sh
printf '%s\n' "$WALK_BACKEND_URL" "$@" > "$CHILD_CALL"
if [ "${INVALID_OUTPUT:-0}" = 1 ]; then printf '\377\n'; fi
if [ "${HOLD_PIPES:-0}" = 1 ]; then
  sleep 60 &
  echo $! > "$GRANDCHILD_PID"
  wait
fi
if [ "${WAIT_CHILD:-0}" = 1 ]; then
  trap 'exit 0' INT TERM
  while :; do sleep 1; done
fi
exit "${CHILD_EXIT:-0}"
''';

class _Fixture {
  _Fixture() : dir = Directory.systemTemp.createTempSync('walk-backend-') {
    Directory('${dir.path}/bin').createSync();
    _script('${dir.path}/bin/docker', _docker);
    _script('${dir.path}/child', _child);
    File(compose).writeAsStringSync('services: {}\n');
  }

  final Directory dir;
  String get compose => '${dir.path}/compose file.yaml';
  String get calls => '${dir.path}/calls';
  String get childCall => '${dir.path}/child-call';
  String get wrapper => '${Directory.current.path}/bin/walk_backend.dart';

  void _script(String path, String content) {
    File(path).writeAsStringSync(content);
    final ProcessResult result = Process.runSync('chmod', <String>['+x', path]);
    if (result.exitCode != 0) {
      throw StateError('chmod failed');
    }
  }

  Map<String, String> env([
    Map<String, String> extra = const <String, String>{},
  ]) => <String, String>{
    'PATH': '${dir.path}/bin:${Platform.environment['PATH']}',
    'CALLS': calls,
    'CHILD_CALL': childCall,
    'UP_STARTED': '${dir.path}/up-started',
    'GRANDCHILD_PID': '${dir.path}/grandchild.pid',
    ...extra,
  };

  List<String> get args => <String>[
    wrapper,
    compose,
    '${dir.path}/child',
    'argument with spaces',
    '--flag',
  ];

  Future<ProcessResult> run([
    Map<String, String> extra = const <String, String>{},
  ]) => Process.run(Platform.resolvedExecutable, args, environment: env(extra));

  List<List<String>> get dockerCalls =>
      File(calls)
          .readAsLinesSync()
          .map((String line) => line.split('|'))
          .toList();

  String project(List<String> call) {
    expect(call.first, 'compose');
    final int projectIndex = call.indexOf('-p');
    expect(projectIndex, greaterThanOrEqualTo(0), reason: '$call');
    expect(call[projectIndex + 1], isNotEmpty);
    final int fileIndex = call.indexOf('-f');
    expect(fileIndex, greaterThanOrEqualTo(0), reason: '$call');
    expect(call[fileIndex + 1], compose);
    return call[projectIndex + 1];
  }

  void expectCleanup(List<List<String>> calls) {
    final List<String> down = calls.last;
    expect(down, containsAllInOrder(<String>['down', '-v']));
    expect(project(down), project(calls.first));
  }
}

// lint-allow: smriti/test-mirror — tests the standalone walk_backend.dart launcher
void main() {
  late _Fixture fixture;
  setUp(() => fixture = _Fixture());
  tearDown(() => fixture.dir.deleteSync(recursive: true));

  test(
    'uses isolated compose projects and passes the gateway URL and arguments',
    () async {
      final ProcessResult first = await fixture.run();
      expect(first.exitCode, 0, reason: '${first.stderr}');
      final List<List<String>> calls = fixture.dockerCalls;
      expect(calls, hasLength(3));
      expect(calls[0], containsAllInOrder(<String>['up', '-d', '--wait']));
      expect(calls[1], containsAllInOrder(<String>['port', 'gateway', '80']));
      expect(fixture.project(calls[1]), fixture.project(calls[0]));
      fixture.expectCleanup(calls);
      expect(File(fixture.childCall).readAsLinesSync(), <String>[
        'http://127.0.0.1:43871',
        'argument with spaces',
        '--flag',
      ]);

      final ProcessResult second = await fixture.run();
      expect(second.exitCode, 0, reason: '${second.stderr}');
      final List<List<String>> allCalls = fixture.dockerCalls;
      expect(allCalls, hasLength(6));
      expect(fixture.project(allCalls[3]), isNot(fixture.project(allCalls[0])));
      fixture.expectCleanup(allCalls.sublist(3));
    },
  );

  test('propagates child failure and tears down volumes', () async {
    final ProcessResult result = await fixture.run(<String, String>{
      'CHILD_EXIT': '37',
    });
    expect(result.exitCode, 37, reason: '${result.stderr}');
    fixture.expectCleanup(fixture.dockerCalls);
  });

  test('tears down even when startup partially fails', () async {
    final ProcessResult result = await fixture.run(<String, String>{
      'UP_EXIT': '17',
    });
    expect(result.exitCode, isNot(0));
    expect(File(fixture.childCall).existsSync(), isFalse);
    final List<List<String>> calls = fixture.dockerCalls;
    expect(calls, hasLength(2));
    expect(calls.first, contains('up'));
    fixture.expectCleanup(calls);
  });

  test('tears down when port discovery fails', () async {
    final ProcessResult result = await fixture.run(<String, String>{
      'PORT_EXIT': '19',
    });
    expect(result.exitCode, isNot(0));
    expect(File(fixture.childCall).existsSync(), isFalse);
    fixture.expectCleanup(fixture.dockerCalls);
  });

  test('rejects invalid gateway ports and cleans up', () async {
    final ProcessResult result = await fixture.run(<String, String>{
      'PORT_OUTPUT': '127.0.0.1:99999',
    });
    expect(result.exitCode, isNot(0));
    expect(File(fixture.childCall).existsSync(), isFalse);
    fixture.expectCleanup(fixture.dockerCalls);
  });

  test('reports cleanup failure after successful child', () async {
    final ProcessResult result = await fixture.run(<String, String>{
      'DOWN_EXIT': '21',
    });
    expect(result.exitCode, isNot(0));
    fixture.expectCleanup(fixture.dockerCalls);
  });

  test('preserves child failure when cleanup also fails', () async {
    final ProcessResult result = await fixture.run(<String, String>{
      'CHILD_EXIT': '37',
      'DOWN_EXIT': '21',
    });
    expect(result.exitCode, 37, reason: '${result.stderr}');
    fixture.expectCleanup(fixture.dockerCalls);
  });

  test('cleans up after non-UTF8 child output', () async {
    final ProcessResult result = await fixture
        .run(<String, String>{'INVALID_OUTPUT': '1'})
        .timeout(const Duration(seconds: 10));
    expect(result.exitCode, 0, reason: '${result.stderr}');
    fixture.expectCleanup(fixture.dockerCalls);
  });

  test('cleans up on SIGTERM when a grandchild holds output pipes', () async {
    final Process process = await Process.start(
      Platform.resolvedExecutable,
      fixture.args,
      environment: fixture.env(<String, String>{'HOLD_PIPES': '1'}),
    );
    final Future<void> out = process.stdout.drain<void>();
    final Future<void> err = process.stderr.drain<void>();
    final File grandchild = File('${fixture.dir.path}/grandchild.pid');
    try {
      final DateTime deadline = DateTime.now().add(const Duration(seconds: 10));
      while (!grandchild.existsSync() && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(
        grandchild.existsSync(),
        isTrue,
        reason: 'grandchild did not start',
      );
      expect(process.kill(), isTrue);
      expect(
        await process.exitCode.timeout(const Duration(seconds: 5)),
        isNot(0),
      );
      fixture.expectCleanup(fixture.dockerCalls);
    } finally {
      if (grandchild.existsSync()) {
        Process.killPid(
          int.parse(grandchild.readAsStringSync().trim()),
          ProcessSignal.sigkill,
        );
      }
      process.kill(ProcessSignal.sigkill);
      await Future.wait(<Future<void>>[out, err])
          .timeout(const Duration(seconds: 5));
    }
  });

  for (final ProcessSignal signal in <ProcessSignal>[
    ProcessSignal.sigint,
    ProcessSignal.sigterm,
  ]) {
    test('cleans up on $signal', () async {
      final Process process = await Process.start(
        Platform.resolvedExecutable,
        fixture.args,
        environment: fixture.env(<String, String>{'WAIT_CHILD': '1'}),
      );
      final Future<String> stdoutDone = process.stdout
          .transform(utf8.decoder)
          .join();
      final Future<String> stderrDone = process.stderr
          .transform(utf8.decoder)
          .join();
      try {
        final DateTime deadline = DateTime.now().add(
          const Duration(seconds: 10),
        );
        while (!File(fixture.childCall).existsSync() &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(
          File(fixture.childCall).existsSync(),
          isTrue,
          reason: 'child did not start',
        );
        expect(process.kill(signal), isTrue);
        final int exitCode = await process.exitCode.timeout(
          const Duration(seconds: 10),
        );
        expect(exitCode, isNot(0));
        fixture.expectCleanup(fixture.dockerCalls);
      } finally {
        process.kill(ProcessSignal.sigkill);
        await stdoutDone.timeout(const Duration(seconds: 5));
        await stderrDone.timeout(const Duration(seconds: 5));
      }
    });
    test('cleans up on $signal during startup', () async {
      final Process process = await Process.start(
        Platform.resolvedExecutable,
        fixture.args,
        environment: fixture.env(<String, String>{'WAIT_UP': '1'}),
      );
      final Future<String> stdoutDone = process.stdout
          .transform(utf8.decoder)
          .join();
      final Future<String> stderrDone = process.stderr
          .transform(utf8.decoder)
          .join();
      try {
        final File started = File('${fixture.dir.path}/up-started');
        final DateTime deadline = DateTime.now().add(
          const Duration(seconds: 10),
        );
        while (!started.existsSync() && DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(
          started.existsSync(),
          isTrue,
          reason: 'compose up did not start',
        );
        expect(process.kill(signal), isTrue);
        expect(
          await process.exitCode.timeout(const Duration(seconds: 10)),
          isNot(0),
        );
        fixture.expectCleanup(fixture.dockerCalls);
      } finally {
        process.kill(ProcessSignal.sigkill);
        await stdoutDone.timeout(const Duration(seconds: 5));
        await stderrDone.timeout(const Duration(seconds: 5));
      }
    });
  }
}
