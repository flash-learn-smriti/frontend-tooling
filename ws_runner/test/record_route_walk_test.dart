@TestOn('linux || mac-os')
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory temp;
  late String script;
  late File fake;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('record-route-walk-');
    final String packageRoot = Directory.current.path.endsWith('/ws_runner')
        ? Directory.current.path
        : '${Directory.current.path}/ws_runner';
    script = '$packageRoot/bin/record_route_walk.dart';
    fake = File('${temp.path}/flutter');
    await fake.writeAsString(r'''#!/bin/sh
printf '%s\n' "$@" > "$CAPTURE_ARGS"
printf '%s' "${WALK_REPORT_DIR-}" > "$CAPTURE_ENV"
printf '%s' "$PWD" > "$CAPTURE_CWD"
echo child-stdout
echo child-stderr >&2
exit "${FAKE_EXIT:-0}"
''');
    final ProcessResult chmod = await Process.run('chmod', <String>[
      '+x',
      fake.path,
    ]);
    expect(chmod.exitCode, 0);
  });

  tearDown(() async => temp.delete(recursive: true));

  Future<ProcessResult> run(
    List<String> args, {
    Map<String, String> env = const <String, String>{},
  }) => Process.run(
    Platform.resolvedExecutable,
    <String>[script, ...args],
    workingDirectory: temp.path,
    environment: <String, String>{
      ...Platform.environment,
      'CAPTURE_ARGS': '${temp.path}/args',
      'CAPTURE_ENV': '${temp.path}/env',
      'CAPTURE_CWD': '${temp.path}/cwd',
      ...env,
    },
  );

  List<String> base(String platform, String executable) => <String>[
    '--root',
    temp.path,
    '--platform',
    platform,
    '--sizes',
    'small,large',
    '--mode',
    'live',
    '--scope',
    'suite',
    '--revision',
    'abc123',
    '--target',
    'integration_test/flow.dart',
    '--',
    executable,
    'arg one',
  ];

  Future<Map<String, dynamic>> metadata() async {
    final Directory runs = Directory('${temp.path}/build/route-walk');
    final File file = File(
      '${runs.listSync().whereType<Directory>().single.path}/run.json',
    );
    return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
  }

  test(
    'propagates exit, stdio and writes unique run metadata with native flag',
    () async {
      final List<String> args = base('linux', fake.path);
      final ProcessResult first = await run(
        args,
        env: <String, String>{'FAKE_EXIT': '17'},
      );
      expect(first.exitCode, 17);
      expect(first.stdout, contains('child-stdout'));
      expect(first.stderr, contains('child-stderr'));
      final List<String> childArgs = await File('${temp.path}/args')
          .readAsLines();
      expect(childArgs.first, 'arg one');
      expect(childArgs.last, startsWith('--file-reporter=json:'));
      final Map<String, dynamic> data = await metadata();
      expect(data, containsPair('platform', 'linux'));
      expect(data, containsPair('sizes', 'small,large'));
      expect(data, containsPair('mode', 'live'));
      expect(data, containsPair('scope', 'suite'));
      expect(
        data,
        containsPair('targets', <String>['integration_test/flow.dart']),
      );
      expect(data, containsPair('revision', 'abc123'));
      expect(data['captured_at'], isA<String>());
      expect(data['exitCode'], 17);
      expect(data['duration_ms'], isA<int>());
      await run(args);
      expect(
        Directory('${temp.path}/build/route-walk').listSync(),
        hasLength(2),
      );
    },
  );

  test(
    'sets web report directory and does not append native reporter',
    () async {
      final ProcessResult result = await run(base('web', fake.path));
      expect(result.exitCode, 0);
      expect(
        await File('${temp.path}/env').readAsString(),
        startsWith('${temp.path}/build/route-walk/run-'),
      );
      expect(await File('${temp.path}/args').readAsLines(), <String>[
        'arg one',
      ]);
    },
  );

  test('does not duplicate a random walk in deterministic captures', () async {
    final ProcessResult result = await run(
      base('web', fake.path),
      env: <String, String>{'WALK_CAPTURE_KIND': 'random', 'FAKE_EXIT': '17'},
    );
    expect(result.exitCode, 17);
    expect(Directory('${temp.path}/build/route-walk').existsSync(), isFalse);
    expect(await File('${temp.path}/env').readAsString(), isEmpty);
  });

  test('forwards SIGTERM and records an interrupted run as nonzero', () async {
    await fake.writeAsString('''#!/bin/sh
trap 'exit 15' TERM
echo ready
for n in 1 2 3 4 5 6 7 8 9 10; do sleep 1; done
exit 0
''');
    final Process recorder = await Process.start(
      Platform.resolvedExecutable,
      <String>[script, ...base('linux', fake.path)],
      workingDirectory: temp.path,
    );
    final Future<void> errors = recorder.stderr.drain<void>();
    try {
      await recorder.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .firstWhere((String line) => line == 'ready')
          .timeout(const Duration(seconds: 8));
      expect(recorder.kill(), isTrue);
      expect(await recorder.exitCode.timeout(const Duration(seconds: 4)), 143);
      final Map<String, dynamic> data = await metadata();
      expect(data['exitCode'], 143);
    } finally {
      recorder.kill();
      await errors;
    }
  });

  test('reports nonexistent executable failure', () async {
    final ProcessResult result = await run(
      base('linux', '${temp.path}/missing'),
    );
    expect(result.exitCode, isNot(0));
    expect(result.stderr, contains('missing'));
    final Map<String, dynamic> data = await metadata();
    expect(data['exitCode'], isNotNull);
  });
}
