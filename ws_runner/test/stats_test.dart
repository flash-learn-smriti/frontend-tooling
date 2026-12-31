import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ws-stats-test-');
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

  test('writes the default report and aggregates workspace coverage per file', () async {
    await write(
      'coverage/lcov.info',
      'TN:\nSF:lib/a.dart\nDA:1,2\nDA:1,0\nDA:2,0\nLF:2\nLH:1\nend_of_record\n'
          'TN:\nSF:lib/b.dart\nDA:4,3\nLF:1\nLH:1\nend_of_record\n',
    );

    final ProcessResult result = await runStats();

    expect(result.exitCode, 0, reason: '${result.stderr}');
    final File report = File('${root.path}/build/quality-stats/index.html');
    expect(report.existsSync(), isTrue);
    final String html = await report.readAsString();
    expect(html, contains('lib&#47;a.dart'));
    expect(html, contains('lib&#47;b.dart'));
    expect(html, contains('2 / 3')); // Two covered lines across three lines.
  });

  test('missing inputs are reported as not run and do not fail', () async {
    final ProcessResult result = await runStats();

    expect(result.exitCode, 0, reason: '${result.stderr}');
    final String html = await File(
      '${root.path}/build/quality-stats/index.html',
    ).readAsString();
    expect(html.toLowerCase(), contains('not run'));
  });

  test(
    'uses optional app coverage and exposes its generated HTML link',
    () async {
      await write(
        'build/quality-stats/coverage-app/lcov.info',
        'TN:\nSF:lib/app.dart\nDA:1,1\nLF:1\nLH:1\nend_of_record\n',
      );
      await write(
        'build/quality-stats/coverage-app/index.html',
        '<html>app coverage</html>',
      );

      final ProcessResult result = await runStats();

      expect(result.exitCode, 0, reason: '${result.stderr}');
      final String html = await File(
        '${root.path}/build/quality-stats/index.html',
      ).readAsString();
      expect(html, contains('coverage-app/index.html'));
      expect(html, contains('app coverage'));
      expect(html, contains('1 / 1'));
    },
  );

  test(
    'bench gate statuses and UI comparison states are distinguished',
    () async {
      await write(
        'build/quality-stats/bench.json',
        jsonEncode(<String, Object?>{
          'rows': <Object?>[
            <String, Object?>{
              'package': 'packages/ok',
              'name': 'steady',
              'us': 110,
              'baseline_us': 100,
              'baseline_metrics': <String, Object?>{'us': 100},
              'metrics': <String, Object?>{'us': 110},
              'delta_percent': 10,
              'worse': <String>['us'],
            },
            <String, Object?>{
              'package': 'packages/foreign',
              'name': 'foreign-run',
              'us': 115,
              'baseline_us': 100,
              'baseline_metrics': <String, Object?>{'us': 100},
              'metrics': <String, Object?>{'us': 115},
              'delta_percent': 15,
              'worse': <String>['us'],
            },
          ],
          'other_machine': <String>['packages/foreign'],
          'failed': <String>['packages/broken'],
          'missing': <String>['packages/empty: cold'],
          'machine': <String, Object?>{'os': 'linux', 'sdk': 'dart'},
        }),
      );
      await write(
        'build/quality-stats/ui/device/no-baseline.json',
        jsonEncode(_ui('scroll', 'no baseline', null)),
      );
      await write(
        'build/quality-stats/ui/device/mismatch.json',
        jsonEncode(
          _ui('launch', 'not comparable', <String, Object?>{'ui_p50_us': 10}),
        ),
      );
      await write(
        'build/quality-stats/ui/device/comparable.json',
        jsonEncode(<String, Object?>{
          ..._ui('browse', 'comparable', <String, Object?>{'ui_p50_us': 100}),
          'baseline_metrics': <String, Object?>{'ui_p50_us': 90},
          'deltas': <String, Object?>{'ui_p50_us': 10},
        }),
      );

      final ProcessResult result = await runStats();

      expect(result.exitCode, 0, reason: '${result.stderr}');
      final String html = await File(
        '${root.path}/build/quality-stats/index.html',
      ).readAsString();
      for (final String status in <String>[
        'packages&#47;ok',
        'packages&#47;foreign',
        'packages&#47;broken',
        'packages&#47;empty',
        'not comparable',
        'no baseline',
        'comparable',
      ]) {
        expect(html.toLowerCase(), contains(status.toLowerCase()));
      }
      expect(html, contains('ui_p50_us'));
    },
  );

  test(
    'environment mismatch never presents the supplied UI delta as regression',
    () async {
      await write(
        'build/quality-stats/ui/device/different.json',
        jsonEncode(<String, Object?>{
          ..._ui('mismatch', 'not comparable', <String, Object?>{
            'ui_p50_us': 300,
          }),
          'baseline_metrics': <String, Object?>{'ui_p50_us': 100},
          'deltas': <String, Object?>{'ui_p50_us': 200},
        }),
      );

      final ProcessResult result = await runStats();

      expect(result.exitCode, 0, reason: '${result.stderr}');
      final String html = await File(
        '${root.path}/build/quality-stats/index.html',
      ).readAsString();
      expect(html.toLowerCase(), contains('not comparable'));
      expect(html, isNot(contains('>200<')));
    },
  );

  test(
    'benchmark machine mismatch suppresses delta and regression styling',
    () async {
      await write(
        'build/quality-stats/bench.json',
        jsonEncode(<String, Object?>{
          'rows': <Object?>[
            <String, Object?>{
              'package': 'packages/mismatch',
              'name': 'mismatch',
              'us': 120,
              'baseline_us': 100,
              'baseline_metrics': <String, Object?>{'us': 100},
              'metrics': <String, Object?>{'us': 120},
              'delta_percent': 20,
              'worse': <String>['us'],
            },
          ],
          'machine': <String, Object?>{'os': 'linux', 'sdk': 'dart'},
          'other_machine': <String>['packages/mismatch'],
          'failed': <String>[],
          'missing': <String>[],
        }),
      );

      final ProcessResult result = await runStats();

      expect(result.exitCode, 0, reason: '${result.stderr}');
      final String html = await File(
        '${root.path}/build/quality-stats/index.html',
      ).readAsString();
      expect(html, contains('mismatch'));
      expect(html.toLowerCase(), contains('not comparable'));
      expect(html, isNot(contains('+20%')));
      expect(html, isNot(contains('<tr class="regression">')));
    },
  );

  test('hostile input is escaped in the report', () async {
    await write(
      'build/quality-stats/bench.json',
      jsonEncode(<String, Object?>{
        'rows': <Object?>[
          <String, Object?>{
            'package': '<script>alert("x")</script>',
            'name': 'hostile',
            'us': 1,
            'baseline_us': 1,
            'baseline_metrics': <String, Object?>{'us': 1},
            'metrics': <String, Object?>{'us': 1},
            'delta_percent': 0,
            'worse': <String>[],
          },
        ],
        'other_machine': <String>[],
        'failed': <String>[],
        'missing': <String>[],
        'machine': <String, Object?>{'os': 'linux', 'sdk': 'dart'},
      }),
    );

    final ProcessResult result = await runStats();

    expect(result.exitCode, 0, reason: '${result.stderr}');
    final String html = await File(
      '${root.path}/build/quality-stats/index.html',
    ).readAsString();
    expect(html, isNot(contains('<script>alert')));
    expect(html, contains('&lt;script&gt;'));
  });

  test('malformed present input warns visibly and exits nonzero', () async {
    await write('coverage/lcov.info', 'SF:lib/broken.dart\nDA:bad\n');

    final ProcessResult result = await runStats();

    expect(result.exitCode, isNot(0));
    final String html = await File(
      '${root.path}/build/quality-stats/index.html',
    ).readAsString();
    expect(html.toLowerCase(), contains('warning'));
  });
}

Map<String, Object?> _ui(
  String scenario,
  String comparison,
  Map<String, Object?>? baselineMetrics,
) => <String, Object?>{
  'scenario': scenario,
  'environment': <String, Object?>{'device': 'device', 'os': 'test'},
  'metrics': <String, Object?>{'ui_p50_us': 120},
  'comparison': comparison,
  'baseline_metrics': ?baselineMetrics,
  if (comparison == 'comparable') 'deltas': <String, Object?>{'ui_p50_us': 20},
};
