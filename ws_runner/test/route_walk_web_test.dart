@TestOn('linux || mac-os')
library;

import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory temp;
  late File pid;
  late File flutterLog;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('route-walk-web-');
    final Directory bin = await Directory('${temp.path}/bin').create();
    pid = File('${temp.path}/driver.pid');
    flutterLog = File('${temp.path}/flutter.log');
    await File('${bin.path}/chromedriver').writeAsString(r'''#!/bin/sh
echo $$ > "$DRIVER_PID_FILE"
if [ "${DRIVER_FAIL:-}" = 1 ]; then
  echo 'driver failed' >&2
  exit 1
fi
echo 'ChromeDriver was started successfully on port 12345.'
exec sleep 5
''');
    await File('${bin.path}/flutter').writeAsString(r'''#!/bin/sh
printf '%s\n' "$@" >> "$FLUTTER_LOG"
for arg in "$@"; do
  if [ "${FLUTTER_FAIL_FIRST:-}" = 1 ] && [ "$arg" = one.dart ]; then
    exit 17
  fi
done
if [ "${FLUTTER_WAIT:-}" = 1 ]; then
  echo $$ > "$FLUTTER_PID_FILE"
  exec sleep 60
fi
exit "${FLUTTER_EXIT:-0}"
''');
    await Process.run('chmod', <String>[
      '+x',
      '${bin.path}/chromedriver',
      '${bin.path}/flutter',
    ]);
  });

  tearDown(() async {
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  Future<ProcessResult> run({
    String? flutterExit,
    String? flutterFailFirst,
    String? driverFail,
    String? backendUrl,
  }) => Process.run(
    'zsh',
    <String>[
      '${Directory.current.path}/bin/route_walk_web.sh',
      'test_driver/route_walk.dart',
      '/tmp/defines.json',
      'desktop,narrow',
      'one.dart',
      'two.dart',
    ],
    environment: <String, String>{
      'PATH': '${temp.path}/bin:${Platform.environment['PATH']}',
      'DRIVER_PID_FILE': pid.path,
      'FLUTTER_LOG': flutterLog.path,
      'FLUTTER_EXIT': ?flutterExit,
      'FLUTTER_FAIL_FIRST': ?flutterFailFirst,
      'DRIVER_FAIL': ?driverFail,
      'WALK_BACKEND_URL': ?backendUrl,
    },
  );

  Future<void> expectDriverStopped() async {
    final String driverPid = (await pid.readAsString()).trim();
    final ProcessResult result = await Process.run('kill', <String>[
      '-0',
      driverPid,
    ]);
    expect(
      result.exitCode,
      isNot(0),
      reason: 'ChromeDriver $driverPid survived the run',
    );
  }

  test('uses the started driver port and stops it after success', () async {
    final ProcessResult result = await run();
    expect(result.exitCode, 0, reason: result.stderr.toString());
    final List<String> args = await flutterLog.readAsLines();
    expect(args.where((String arg) => arg == '12345').length, 2);
    expect(args.where((String arg) => arg == '--driver-port').length, 2);
    expect(
      args.where((String arg) => arg == '--web-hostname=127.0.0.1'),
      hasLength(2),
    );
    await expectDriverStopped();
  });

  test('forwards the backend URL to each Flutter invocation', () async {
    final ProcessResult result = await run(
      backendUrl: 'http://127.0.0.1:43123',
    );
    expect(result.exitCode, 0, reason: result.stderr.toString());
    final List<String> args = await flutterLog.readAsLines();
    expect(
      args.where((String arg) => arg == '--web-hostname=127.0.0.1'),
      hasLength(2),
    );
    expect(
      args.where(
        (String arg) =>
            arg == '--dart-define=WALK_BACKEND_URL=http://127.0.0.1:43123',
      ),
      hasLength(2),
    );
    await expectDriverStopped();
  });

  test(
    'uses the backend hostname for an explicit localhost override',
    () async {
      final ProcessResult result = await run(
        backendUrl: 'http://localhost:43123',
      );
      expect(result.exitCode, 0, reason: result.stderr.toString());
      final List<String> args = await flutterLog.readAsLines();
      expect(
        args.where((String arg) => arg == '--web-hostname=localhost'),
        hasLength(2),
      );
      await expectDriverStopped();
    },
  );

  test(
    'rejects unsupported backend origins before starting processes',
    () async {
      for (final String url in <String>[
        'http://[::1]:43123',
        'http://example.com:43123',
        'http://localhost.example.com:43123',
        'https://localhost:43123',
      ]) {
        final ProcessResult result = await run(backendUrl: url);
        expect(result.exitCode, isNot(0), reason: url);
        expect(result.stderr.toString(), contains('WALK_BACKEND_URL'));
        expect(pid.existsSync(), isFalse);
        expect(flutterLog.existsSync(), isFalse);
      }
    },
  );

  test('propagates Flutter failure and stops the driver', () async {
    final ProcessResult result = await run(flutterExit: '17');
    expect(result.exitCode, isNot(0));
    expect(flutterLog.existsSync(), isTrue);
    await expectDriverStopped();
  });

  test('runs later targets after the first Flutter failure', () async {
    final ProcessResult result = await run(flutterFailFirst: '1');
    expect(result.exitCode, isNot(0));
    await expectDriverStopped();
    final List<String> args = await flutterLog.readAsLines();
    expect(
      args.where((String arg) => arg == 'one.dart' || arg == 'two.dart'),
      <String>['one.dart', 'two.dart'],
    );
  });

  test('stops ChromeDriver on direct SIGTERM during Flutter', () async {
    final File flutterPid = File('${temp.path}/flutter.pid');
    final Process process = await Process.start(
      'zsh',
      <String>[
        '${Directory.current.path}/bin/route_walk_web.sh',
        'test_driver/route_walk.dart',
        '/tmp/defines.json',
        'desktop',
        'one.dart',
      ],
      environment: <String, String>{
        'PATH': '${temp.path}/bin:${Platform.environment['PATH']}',
        'DRIVER_PID_FILE': pid.path,
        'FLUTTER_LOG': flutterLog.path,
        'FLUTTER_WAIT': '1',
        'FLUTTER_PID_FILE': flutterPid.path,
      },
    );
    final Future<void> out = process.stdout.drain<void>();
    final Future<void> err = process.stderr.drain<void>();
    try {
      final DateTime deadline = DateTime.now().add(const Duration(seconds: 10));
      while (!flutterPid.existsSync() && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(flutterPid.existsSync(), isTrue, reason: 'Flutter did not start');
      expect(process.kill(), isTrue);
      expect(
        await process.exitCode.timeout(const Duration(seconds: 5)),
        isNot(0),
      );
      await expectDriverStopped();
    } finally {
      if (flutterPid.existsSync()) {
        Process.killPid(
          int.parse((await flutterPid.readAsString()).trim()),
          ProcessSignal.sigkill,
        );
      }
      if (pid.existsSync()) {
        Process.killPid(
          int.parse((await pid.readAsString()).trim()),
          ProcessSignal.sigkill,
        );
      }
      process.kill(ProcessSignal.sigkill);
      await Future.wait(<Future<void>>[out, err])
          .timeout(const Duration(seconds: 5));
    }
  });

  test('reports driver startup failure without launching Flutter', () async {
    final ProcessResult result = await run(driverFail: '1');
    expect(result.exitCode, isNot(0));
    expect(result.stderr.toString(), contains('driver failed'));
    expect(flutterLog.existsSync(), isFalse);
    await expectDriverStopped();
  });
}
