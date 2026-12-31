import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ws-walk-stats-test-');
  });

  tearDown(() async {
    if (root.existsSync()) {
      await root.delete(recursive: true);
    }
  });

  Future<ProcessResult> runStats() => Process.run(
    Platform.resolvedExecutable,
    <String>['bin/ws.dart', '--root', root.path, 'stats'],
    workingDirectory: Directory.current.path,
  );

  Future<void> write(String relative, String contents) async {
    final File file = File('${root.path}/$relative');
    await file.parent.create(recursive: true);
    await file.writeAsString(contents);
  }

  Future<String> report() =>
      File('${root.path}/build/quality-stats/index.html').readAsString();

  String randomRun({
    required String platform,
    required String size,
    required int? exitCode,
    String? extraMetadata,
  }) => jsonEncode(<String, Object?>{
    'platform': platform,
    'size': size,
    'config': <String, Object?>{
      'seed': 42,
      'maxSteps': 23,
      'maxWalks': 4,
      'maxTime': null,
    },
    'exitCode': exitCode,
    'revision': ?extraMetadata,
  });

  String routeRun({
    required String platform,
    required int? exitCode,
    required String mode,
    required String scope,
    required List<String> targets,
    String? metadata,
  }) => jsonEncode(<String, Object?>{
    'platform': platform,
    'sizes': 'desktop,narrow',
    'mode': mode,
    'scope': scope,
    'targets': targets,
    'exitCode': exitCode,
    'captured_at': ?metadata,
  });

  test(
    'aggregates random walk platforms, configuration, outcomes and safe traces',
    () async {
      await write(
        'build/random-walk/run-desktop/run.json',
        randomRun(platform: 'desktop', size: 'desktop', exitCode: 0),
      );
      await write(
        'build/random-walk/run-desktop/trace.jsonl',
        <String>[
          jsonEncode(<String, Object?>{
            'type': 'step',
            'walk': 1,
            'step': 0,
            'action': <String, Object?>{
              'type': 'tap',
              'kind': 'button',
              'arguments': 'PRIVATE_ACTION_ARGUMENT',
            },
          }),
          jsonEncode(<String, Object?>{
            'type': 'step',
            'walk': 1,
            'step': 1,
            'action': <String, Object?>{'type': 'tap'},
          }),
          jsonEncode(<String, Object?>{
            'type': 'failure',
            'walk': 1,
            'step': 1,
            'action': <String, Object?>{
              'type': 'tap',
              'arguments': 'PRIVATE_FAILURE_ARGUMENT',
            },
            'error': 'PRIVATE_RANDOM_ERROR\nPRIVATE_STACK_TRACE',
          }),
        ].join('\n'),
      );
      await write(
        'build/random-walk/run-web/run.json',
        randomRun(
          platform: 'web',
          size: 'narrow',
          exitCode: 9,
          extraMetadata: '<old-revision>',
        ),
      );
      await write(
        'build/random-walk/run-web/trace.jsonl',
        '${jsonEncode(<String, Object?>{
          'type': 'failure',
          'walk': 1,
          'step': 1,
          'action': <String, Object?>{'type': 'swipe'},
          'error': 'Web failed\nprivate log',
        })}\n',
      );
      await write(
        'build/random-walk/run-android/run.json',
        randomRun(platform: 'android', size: 'mobile', exitCode: null),
      );

      final ProcessResult result = await runStats();

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final String html = await report();
      for (final String visible in <String>[
        'desktop',
        'web',
        'android',
        'narrow',
        'mobile',
        'SEED=42 MAX_STEPS=23 MAX_WALKS=4 just random-walk',
        'failed (exit 9)',
        'last attempted action: tap',
        'in progress',
        '1 walks attempted',
        '2 steps attempted',
      ]) {
        expect(html.toLowerCase(), contains(visible.toLowerCase()));
      }
      for (final String secret in <String>[
        'PRIVATE_ACTION_ARGUMENT',
        'PRIVATE_FAILURE_ARGUMENT',
        'PRIVATE_STACK_TRACE',
        'private log',
        'PRIVATE_RANDOM_ERROR',
      ]) {
        expect(html, isNot(contains(secret)));
      }
      expect(html, isNot(contains('<script>')));
      expect(html, contains('&lt;old-revision&gt;'));
    },
  );

  test(
    'reports random walk without trace as incomplete and ignores old metadata',
    () async {
      await write(
        'build/random-walk/run-old/run.json',
        randomRun(
          platform: 'desktop',
          size: 'desktop',
          exitCode: 0,
          extraMetadata: 'legacy-revision',
        ),
      );

      final ProcessResult result = await runStats();

      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      final String html = await report();
      expect(html.toLowerCase(), contains('desktop'));
      expect(html.toLowerCase(), contains('no trace saved'));
    },
  );

  test('aggregates native and web route walk cases, timing, failures and scope', () async {
    await write(
      'build/route-walk/run-linux/run.json',
      routeRun(
        platform: 'linux',
        exitCode: 0,
        mode: 'offline',
        scope: 'suite',
        targets: <String>['all'],
      ),
    );
    await write(
      'build/route-walk/run-linux/events.jsonl',
      <String>[
        jsonEncode(<String, Object?>{
          'type': 'suite',
          'suite': <String, Object?>{'id': 1, 'path': 'test/suite.dart'},
        }),
        jsonEncode(<String, Object?>{
          'type': 'testStart',
          'time': 1,
          'test': <String, Object?>{'id': 10, 'name': 'passes', 'suiteID': 1},
        }),
        jsonEncode(<String, Object?>{
          'type': 'testDone',
          'testID': 10,
          'result': 'success',
          'time': 12,
        }),
        jsonEncode(<String, Object?>{
          'type': 'testStart',
          'time': 2,
          'test': <String, Object?>{
            'id': 11,
            'name': 'fails <bad>',
            'suiteID': 1,
          },
        }),
        jsonEncode(<String, Object?>{
          'type': 'error',
          'testID': 11,
          'error': 'Expected card\nSensitive failure detail',
          'isFailure': true,
          'time': 4,
        }),
        jsonEncode(<String, Object?>{
          'type': 'testDone',
          'testID': 11,
          'result': 'failure',
          'time': 19,
        }),
        jsonEncode(<String, Object?>{
          'type': 'testStart',
          'time': 3,
          'test': <String, Object?>{'id': 12, 'name': 'skips', 'suiteID': 1},
        }),
        jsonEncode(<String, Object?>{
          'type': 'testDone',
          'testID': 12,
          'result': 'success',
          'skipped': true,
          'time': 3,
        }),
        jsonEncode(<String, Object?>{
          'type': 'done',
          'success': false,
          'time': 34,
        }),
      ].join('\n'),
    );
    await write(
      'build/route-walk/run-web/run.json',
      routeRun(
        platform: 'web',
        exitCode: 1,
        mode: 'live',
        scope: 'filtered',
        targets: <String>['integration_test/one.dart'],
        metadata: 'old-date',
      ),
    );
    await write(
      'build/route-walk/run-web/cases-one.json',
      jsonEncode(<Map<String, Object?>>[
        <String, Object?>{
          'name': 'web pass',
          'status': 'passed',
          'duration_ms': 8,
        },
        <String, Object?>{
          'name': 'web fail',
          'status': 'failed',
          'duration_ms': 21,
          'error': 'Web case failure',
        },
        <String, Object?>{'name': 'web skip', 'status': 'skipped'},
      ]),
    );
    await write(
      'build/route-walk/run-android/run.json',
      routeRun(
        platform: 'android',
        exitCode: 0,
        mode: 'offline',
        scope: 'smoke',
        targets: <String>['smoke_test.dart'],
      ),
    );
    await write(
      'build/route-walk/run-android/events.jsonl',
      '${jsonEncode(<String, Object?>{'type': 'done', 'success': true, 'time': 5})}\n',
    );

    final ProcessResult result = await runStats();

    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final String html = await report();
    for (final String visible in <String>[
      'linux',
      'web',
      'android',
      'offline',
      'live',
      'suite',
      'filtered',
      'smoke',
      'integration_test&#47;one.dart',
      'passes',
      'fails',
      'skips',
      'Expected card',
      'Passed',
      'Failed',
      'Skipped',
      'web pass',
      'web fail',
      'web skip',
      '1 passed · 1 failed · 1 skipped',
      '11 ms',
      '17 ms',
      '21 ms',
    ]) {
      expect(html.toLowerCase(), contains(visible.toLowerCase()));
    }
    expect(html, isNot(contains('Sensitive failure detail')));
    expect(html, isNot(contains('<bad>')));
    expect(html, contains('&lt;bad&gt;'));
  });

  test('distinguishes missing captures, incomplete runs and old optional metadata', () async {
    await write(
      'build/route-walk/run-incomplete/run.json',
      routeRun(
        platform: 'macos',
        exitCode: null,
        mode: 'offline',
        scope: 'suite',
        targets: <String>['all'],
        metadata: 'legacy-captured-at',
      ),
    );
    await write(
      'build/route-walk/run-incomplete/events.jsonl',
      '${jsonEncode(<String, Object?>{
        'type': 'testStart',
        'test': <String, Object?>{'id': 1, 'name': 'unfinished', 'suiteID': 0},
      })}\n',
    );

    final ProcessResult result = await runStats();

    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final String html = await report();
    expect(html.toLowerCase(), contains('macos'));
    expect(html.toLowerCase(), contains('incomplete'));
    expect(html.toLowerCase(), contains('not run'));
    expect(html.toLowerCase(), isNot(contains('all tests passed')));
  });

  test('malformed captures are visible and exit nonzero; live partial trace is tolerated', () async {
    await write(
      'build/random-walk/run-live/run.json',
      randomRun(platform: 'desktop', size: 'desktop', exitCode: null),
    );
    await write(
      'build/random-walk/run-live/trace.jsonl',
      '${jsonEncode(<String, Object?>{
        'type': 'step',
        'walk': 1,
        'step': 1,
        'action': <String, Object?>{'type': 'tap'},
      })}\n{"type":"step"',
    );
    await write('build/route-walk/run-broken/run.json', '{not json');

    final ProcessResult result = await runStats();

    expect(result.exitCode, isNot(0));
    final String html = await report();
    expect(html.toLowerCase(), contains('warning'));
    expect(html.toLowerCase(), contains('invalid'));
    expect(html, contains('tap'));
  });
}
