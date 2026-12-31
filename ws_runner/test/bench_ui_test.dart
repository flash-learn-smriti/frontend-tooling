import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  group('bench_ui', () {
    late Directory directory;
    late File input;
    late File baseline;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('bench-ui-test-');
      input = File('${directory.path}/input.json');
      baseline = File('${directory.path}/baseline.json');
    });

    tearDown(() {
      if (directory.existsSync()) {
        directory.deleteSync(recursive: true);
      }
    });

    test(
      'writes nearest-rank metrics using median per-run statistics',
      () async {
        await _writeInput(input, <List<List<int>>>[
          <List<int>>[
            <int>[100, 500],
            <int>[200, 300],
            <int>[300, 200],
            <int>[400, 100],
          ],
          <List<int>>[
            <int>[100, 100],
            <int>[200, 200],
            <int>[300, 300],
            <int>[400, 400],
          ],
        ]);

        final ProcessResult result = await _run(input, baseline, update: true);

        expect(result.exitCode, 0, reason: result.stderr.toString());
        final Map<String, Object?> stored =
            jsonDecode(await baseline.readAsString()) as Map<String, Object?>;
        final Map<String, Object?> metrics =
            stored['metrics']! as Map<String, Object?>;
        expect(metrics['ui_p50_us'], 200);
        expect(metrics['ui_p90_us'], 400);
        expect(metrics['ui_p99_us'], 400);
        expect(metrics['raster_p50_us'], 200);
        expect(metrics['raster_p90_us'], 450);
        expect(metrics['raster_p99_us'], 450);
        expect(metrics['over_budget_pct'], 0);
        expect(metrics['severe_frames'], 0);
        expect(metrics['longest_streak'], 0);
      },
    );

    test('exports dashboard report statuses and preserves stdout', () async {
      await _writeInput(input, <List<List<int>>>[_samples()]);
      final File reportFile = File('${directory.path}/report.json');

      final ProcessResult absent = await _run(
        input,
        baseline,
        report: reportFile,
        revision: 'abc123',
      );
      expect(absent.exitCode, 0, reason: absent.stderr.toString());
      expect(absent.stdout.toString(), isNotEmpty);
      Map<String, Object?> report =
          jsonDecode(await reportFile.readAsString()) as Map<String, Object?>;
      expect(report['comparison'], 'no baseline');
      expect(report, isNot(contains('baseline_metrics')));
      expect(report['revision'], 'abc123');
      expect(DateTime.parse(report['captured_at']! as String).isUtc, isTrue);
      expect(report['sample_counts'], <int>[4]);

      expect((await _run(input, baseline, update: true)).exitCode, 0);
      final String previous = await baseline.readAsString();
      await _writeInput(input, <List<List<int>>>[_samples()], device: 'other');
      final ProcessResult incomparable = await _run(
        input,
        baseline,
        report: reportFile,
      );
      expect(incomparable.exitCode, 0, reason: incomparable.stderr.toString());
      report =
          jsonDecode(await reportFile.readAsString()) as Map<String, Object?>;
      expect(report['comparison'], 'not comparable');
      expect(report, isNot(contains('baseline_metrics')));
      expect(await baseline.readAsString(), previous);

      await _writeInput(input, <List<List<int>>>[_samples()]);
      final ProcessResult comparable = await _run(
        input,
        baseline,
        report: reportFile,
      );
      expect(comparable.exitCode, 0, reason: comparable.stderr.toString());
      report =
          jsonDecode(await reportFile.readAsString()) as Map<String, Object?>;
      expect(report['comparison'], 'comparable');
      expect(report['baseline_metrics'], contains('ui_p50_us'));
      expect((report['deltas']! as Map<String, Object?>)['ui_p50_us'], 0);
      expect(await baseline.readAsString(), previous);

      await _writeInput(input, <List<List<int>>>[
        <List<int>>[
          <int>[200, 200],
          <int>[300, 300],
          <int>[400, 400],
          <int>[500, 500],
        ],
      ]);
      final ProcessResult updateWithReport = await _run(
        input,
        baseline,
        report: reportFile,
        update: true,
      );
      expect(
        updateWithReport.exitCode,
        0,
        reason: updateWithReport.stderr.toString(),
      );
      report =
          jsonDecode(await reportFile.readAsString()) as Map<String, Object?>;
      expect(
        (report['baseline_metrics']! as Map<String, Object?>)['ui_p50_us'],
        200,
      );
      expect((report['deltas']! as Map<String, Object?>)['ui_p50_us'], 100);
      final Map<String, Object?> updated =
          jsonDecode(await baseline.readAsString()) as Map<String, Object?>;
      expect((updated['metrics']! as Map<String, Object?>)['ui_p50_us'], 300);
    });

    test('report cannot overwrite input or baseline', () async {
      await _writeInput(input, <List<List<int>>>[_samples()]);
      final String originalInput = await input.readAsString();
      expect(
        (await _run(input, baseline, report: input, update: true)).exitCode,
        isNot(0),
      );
      expect(await input.readAsString(), originalInput);
      expect(baseline.existsSync(), isFalse);

      expect((await _run(input, baseline, update: true)).exitCode, 0);
      final String originalBaseline = await baseline.readAsString();
      expect(
        (await _run(input, baseline, report: baseline, update: true)).exitCode,
        isNot(0),
      );
      expect(await baseline.readAsString(), originalBaseline);

      final File state = File('${directory.path}/state.json');
      await state.writeAsString(
        jsonEncode(<String, Object?>{
          'before': <String, Object?>{},
          'after': <String, Object?>{},
        }),
      );
      final String originalState = await state.readAsString();
      expect(
        (await _run(input, baseline, report: state, state: state)).exitCode,
        isNot(0),
      );
      expect(await state.readAsString(), originalState);
    });

    test('reports ordered per-run sample counts in report-only JSON', () async {
      await _writeInput(input, <List<List<int>>>[
        _samples(),
        <List<int>>[
          <int>[700, 800],
        ],
      ]);

      final ProcessResult result = await _run(input, baseline);

      expect(result.exitCode, 0, reason: result.stderr.toString());
      final Map<String, Object?> report =
          jsonDecode(result.stdout.toString()) as Map<String, Object?>;
      expect(report['sample_counts'], <int>[4, 1]);
      expect(baseline.existsSync(), isFalse);
    });

    test('prints ordered sample counts in pretty report-only output', () async {
      await _writeInput(input, <List<List<int>>>[
        _samples(),
        <List<int>>[
          <int>[700, 800],
        ],
      ]);

      final ProcessResult result = await _run(input, baseline, pretty: true);

      expect(result.exitCode, 0, reason: result.stderr.toString());
      expect(result.stdout.toString(), contains('Samples per run: 4, 1'));
      expect(baseline.existsSync(), isFalse);
    });

    test(
      'counts an over-budget frame once and records a consecutive streak',
      () async {
        await _writeInput(input, <List<List<int>>>[
          <List<int>>[
            <int>[35000, 35000],
            <int>[17000, 0],
            <int>[0, 1000],
            <int>[1000, 0],
          ],
        ]);

        final ProcessResult result = await _run(input, baseline, update: true);

        expect(result.exitCode, 0, reason: result.stderr.toString());
        final Map<String, Object?> stored =
            jsonDecode(await baseline.readAsString()) as Map<String, Object?>;
        final Map<String, Object?> metrics =
            stored['metrics']! as Map<String, Object?>;
        expect(metrics['over_budget_pct'], 50);
        expect(metrics['severe_frames'], 1);
        expect(metrics['longest_streak'], 2);
      },
    );

    test('refuses to replace another scenario or device baseline but allows environment refresh', () async {
      await _writeInput(input, <List<List<int>>>[_samples()]);
      expect((await _run(input, baseline, update: true)).exitCode, 0);
      final String original = await baseline.readAsString();

      await _writeInput(input, <List<List<int>>>[
        _samples(),
      ], device: 'other-device');
      final ProcessResult deviceResult = await _run(
        input,
        baseline,
        update: true,
      );
      expect(deviceResult.exitCode, isNot(0));
      expect(await baseline.readAsString(), original);

      await _writeInput(input, <List<List<int>>>[
        _samples(),
      ], scenario: 'other.flow');
      final ProcessResult scenarioResult = await _run(
        input,
        baseline,
        update: true,
      );
      expect(scenarioResult.exitCode, isNot(0));
      expect(await baseline.readAsString(), original);

      await _writeInput(
        input,
        <List<List<int>>>[_samples()],
        os: 'new-os',
        fixture: 'v2',
      );
      final ProcessResult refreshResult = await _run(
        input,
        baseline,
        update: true,
      );
      expect(
        refreshResult.exitCode,
        0,
        reason: refreshResult.stderr.toString(),
      );
      final Map<String, Object?> refreshed =
          jsonDecode(await baseline.readAsString()) as Map<String, Object?>;
      final Map<String, Object?> environment =
          refreshed['environment']! as Map<String, Object?>;
      expect(environment['device'], 'test-device');
      expect(environment['os'], 'new-os');
      expect(environment['fixture'], 'v2');
    });

    test('reports environment mismatch as not comparable without replacing baseline', () async {
      await _writeInput(input, <List<List<int>>>[_samples()]);
      expect((await _run(input, baseline, update: true)).exitCode, 0);
      final String original = await baseline.readAsString();

      await _writeInput(input, <List<List<int>>>[
        _samples(),
      ], device: 'other-device');
      final ProcessResult result = await _run(input, baseline);

      expect(result.exitCode, 0, reason: result.stderr.toString());
      final Map<String, Object?> report =
          jsonDecode(result.stdout.toString()) as Map<String, Object?>;
      expect(report['comparable'], isFalse);
      expect(await baseline.readAsString(), original);
    });

    test(
      'compatible comparison reports deltas without changing the baseline',
      () async {
        await _writeInput(input, <List<List<int>>>[_samples()]);
        expect((await _run(input, baseline, update: true)).exitCode, 0);
        final String original = await baseline.readAsString();

        await _writeInput(input, <List<List<int>>>[
          <List<int>>[
            <int>[200, 100],
            <int>[300, 200],
            <int>[400, 300],
            <int>[500, 400],
          ],
        ]);
        final ProcessResult result = await _run(input, baseline);

        expect(result.exitCode, 0, reason: result.stderr.toString());
        final Map<String, Object?> report =
            jsonDecode(result.stdout.toString()) as Map<String, Object?>;
        expect(report['comparable'], isTrue);
        expect((report['deltas']! as Map<String, Object?>)['ui_p50_us'], 100);
        expect(await baseline.readAsString(), original);
      },
    );

    test(
      'invalid input fails and never overwrites an existing baseline',
      () async {
        await _writeInput(input, <List<List<int>>>[_samples()]);
        expect((await _run(input, baseline, update: true)).exitCode, 0);
        final String original = await baseline.readAsString();

        await input.writeAsString(
          jsonEncode(<String, Object?>{
            'scenario': 'browse.scroll',
            'environment': _environment(),
            'runs': <Object?>[
              <Object?>[
                <int>[-1, 20],
              ],
            ],
          }),
        );
        final ProcessResult result = await _run(input, baseline, update: true);

        expect(result.exitCode, isNot(0));
        expect(await baseline.readAsString(), original);
      },
    );

    test('rejects missing runs and empty samples', () async {
      await _writeInput(input, <List<List<int>>>[<List<int>>[]]);
      final ProcessResult result = await _run(input, baseline);
      expect(result.exitCode, isNot(0));
      expect(baseline.existsSync(), isFalse);
    });

    test(
      'reports nearest-rank action latency metrics and compares deltas',
      () async {
        await _writeLatencyInput(input, <int>[
          10,
          20,
          30,
          40,
          50,
          60,
          70,
          80,
          90,
          100,
        ]);

        final ProcessResult update = await _run(input, baseline, update: true);
        expect(update.exitCode, 0, reason: update.stderr.toString());
        final Map<String, Object?> stored =
            jsonDecode(await baseline.readAsString()) as Map<String, Object?>;
        final Map<String, Object?> metrics =
            stored['metrics']! as Map<String, Object?>;
        expect(metrics['latency_p50_us'], 50);
        expect(metrics['latency_p90_us'], 90);
        expect(metrics['latency_max_us'], 100);

        await _writeLatencyInput(input, <int>[
          20,
          30,
          40,
          50,
          60,
          70,
          80,
          90,
          100,
          110,
        ]);
        final ProcessResult compare = await _run(input, baseline);
        expect(compare.exitCode, 0, reason: compare.stderr.toString());
        final Map<String, Object?> report =
            jsonDecode(compare.stdout.toString()) as Map<String, Object?>;
        expect(report['comparable'], isTrue);
        expect(
          (report['deltas']! as Map<String, Object?>)['latency_p50_us'],
          10,
        );
        expect(
          (report['deltas']! as Map<String, Object?>)['latency_p90_us'],
          10,
        );
        expect(
          (report['deltas']! as Map<String, Object?>)['latency_max_us'],
          10,
        );
      },
    );

    test(
      'rejects malformed, empty, and mismatched capture samples safely',
      () async {
        for (final Map<String, Object?> invalid in <Map<String, Object?>>[
          <String, Object?>{'latency_us': <Object?>[]},
          <String, Object?>{
            'latency_us': <Object?>[1, 0, 3],
          },
          <String, Object?>{
            'latency_us': <Object?>[1, -2, 3],
          },
          <String, Object?>{
            'latency_us': <Object?>[1, 2.5, 3],
          },
          <String, Object?>{
            'latency_us': <Object?>[1, '2', 3],
          },
          <String, Object?>{
            'latency_us': <int>[1, 2, 3],
            'runs': <Object?>[
              <Object?>[
                <int>[1, 1],
              ],
            ],
          },
          <String, Object?>{
            'latency_us': <int>[1],
            'runs': <Object?>[<Object?>[]],
          },
          <String, Object?>{
            'latency_us': <int>[1],
            'runs': <Object?>[
              <Object?>[
                <int>[1],
              ],
            ],
          },
        ]) {
          await input.writeAsString(
            jsonEncode(<String, Object?>{
              'scenario': 'browse.scroll',
              'environment': _environment(),
              ...invalid,
            }),
          );
          final ProcessResult result = await _run(
            input,
            baseline,
            update: true,
          );
          expect(result.exitCode, isNot(0), reason: 'accepted $invalid');
          expect(baseline.existsSync(), isFalse);
        }
      },
    );

    test('reports build and raster metrics beside action latency', () async {
      await _writeActionInput(input, <int>[30000, 50000]);

      final ProcessResult json = await _run(input, baseline);

      expect(json.exitCode, 0, reason: json.stderr.toString());
      final Map<String, Object?> report =
          jsonDecode(json.stdout.toString()) as Map<String, Object?>;
      final Map<String, Object?> metrics =
          report['metrics']! as Map<String, Object?>;
      expect(metrics['latency_p50_us'], 30000);
      expect(metrics['ui_p50_us'], 2000);
      expect(metrics['ui_max_us'], 9000);
      expect(metrics['raster_max_us'], 8000);
      expect(metrics['over_8ms_pct'], 25);
      expect(metrics['over_budget_pct'], 0);
      expect(report['sample_counts'], <int>[2]);
      expect(report['frame_counts'], <int>[4, 4]);

      final ProcessResult pretty = await _run(input, baseline, pretty: true);
      expect(pretty.stdout.toString(), contains('Latency samples: 2'));
      expect(pretty.stdout.toString(), contains('Frames per run: 4, 4'));
    });

    test(
      'compares and upgrades a latency-only baseline with frame metrics',
      () async {
        await _writeLatencyInput(input, <int>[20000, 40000]);
        expect((await _run(input, baseline, update: true)).exitCode, 0);
        await _writeActionInput(input, <int>[30000, 50000]);

        final ProcessResult compare = await _run(input, baseline);
        final Map<String, Object?> report =
            jsonDecode(compare.stdout.toString()) as Map<String, Object?>;
        expect(report['comparable'], isTrue);
        expect(report['deltas'], <String, Object?>{
          'latency_p50_us': 10000,
          'latency_p90_us': 10000,
          'latency_max_us': 10000,
        });

        final ProcessResult update = await _run(input, baseline, update: true);
        expect(update.exitCode, 0, reason: update.stderr.toString());
        final Map<String, Object?> stored =
            jsonDecode(await baseline.readAsString()) as Map<String, Object?>;
        expect(stored['metrics'], contains('raster_max_us'));
      },
    );

    test('compares a frame baseline recorded before the maximums', () async {
      await _writeInput(input, <List<List<int>>>[_samples()]);
      expect((await _run(input, baseline, update: true)).exitCode, 0);
      final Map<String, Object?> stored =
          jsonDecode(await baseline.readAsString()) as Map<String, Object?>;
      (stored['metrics']! as Map<String, Object?>)
        ..remove('ui_max_us')
        ..remove('raster_max_us')
        ..remove('over_8ms_pct');
      await baseline.writeAsString(jsonEncode(stored));

      final ProcessResult compare = await _run(input, baseline);

      final Map<String, Object?> report =
          jsonDecode(compare.stdout.toString()) as Map<String, Object?>;
      expect(report['comparable'], isTrue);
      expect(report['deltas'], isNot(contains('ui_max_us')));
      expect((report['deltas']! as Map<String, Object?>)['ui_p50_us'], 0);
      expect((await _run(input, baseline, update: true)).exitCode, 0);
    });

    test('reports CPU, memory and device state when recorded', () async {
      await _writeActionInput(
        input,
        <int>[30000, 50000],
        resources: <String, Object?>{
          'cpu_us': <int>[70000, 90000],
          'rss_kb': <int>[210000, 205000],
        },
      );
      final File state = File('${directory.path}/state.json');
      await state.writeAsString(
        jsonEncode(<String, Object?>{
          'before': <String, Object?>{
            'battery_pct': 91,
            'battery_temp_c': 31.2,
            'thermal_status': 0,
          },
          'after': <String, Object?>{
            'battery_pct': 90,
            'battery_temp_c': 36.5,
            'thermal_status': 1,
          },
        }),
      );

      final ProcessResult result = await _run(input, baseline, state: state);

      expect(result.exitCode, 0, reason: result.stderr.toString());
      final Map<String, Object?> report =
          jsonDecode(result.stdout.toString()) as Map<String, Object?>;
      final Map<String, Object?> metrics =
          report['metrics']! as Map<String, Object?>;
      expect(metrics['cpu_p50_us'], 70000);
      expect(metrics['cpu_max_us'], 90000);
      expect(metrics['rss_max_kb'], 210000);
      expect(report['device_state'], contains('after'));

      final ProcessResult pretty = await _run(
        input,
        baseline,
        pretty: true,
        state: state,
      );
      expect(
        pretty.stdout.toString(),
        allOf(
          contains('Device before: battery 91%, 31.2 °C, thermal status 0'),
          contains('Device after: battery 90%, 36.5 °C, thermal status 1'),
          contains('Warning: the phone was throttling'),
        ),
      );
    });

    test('rejects resource samples that do not match the runs', () async {
      for (final Object? cpu in <Object?>[
        <int>[70000],
        <int>[70000, 0],
        'fast',
      ]) {
        await _writeActionInput(
          input,
          <int>[30000, 50000],
          resources: <String, Object?>{'cpu_us': cpu},
        );
        final ProcessResult result = await _run(input, baseline);
        expect(result.exitCode, 64, reason: 'accepted $cpu');
      }
    });

    test('refuses to replace a frame baseline with action frames', () async {
      await _writeInput(input, <List<List<int>>>[_samples()]);
      expect((await _run(input, baseline, update: true)).exitCode, 0);
      final String original = await baseline.readAsString();

      await _writeActionInput(input, <int>[30000, 50000]);
      final ProcessResult result = await _run(input, baseline, update: true);

      expect(result.exitCode, isNot(0));
      expect(await baseline.readAsString(), original);
    });

    test(
      'refuses to replace a frame baseline with action latency data',
      () async {
        await _writeInput(input, <List<List<int>>>[_samples()]);
        expect((await _run(input, baseline, update: true)).exitCode, 0);
        final String original = await baseline.readAsString();

        await _writeLatencyInput(input, <int>[100, 200, 300]);
        final ProcessResult result = await _run(input, baseline, update: true);
        expect(result.exitCode, isNot(0));
        expect(await baseline.readAsString(), original);
      },
    );

    test(
      'refuses to overwrite corrupted or ambiguous metric baselines',
      () async {
        await _writeInput(input, <List<List<int>>>[_samples()]);
        final Map<String, num> frameMetrics = <String, num>{
          'ui_p50_us': 100,
          'ui_p90_us': 200,
          'ui_p99_us': 300,
          'raster_p50_us': 100,
          'raster_p90_us': 200,
          'raster_p99_us': 300,
          'over_budget_pct': 0,
          'severe_frames': 0,
          'longest_streak': 0,
        };
        final List<Map<String, num>> invalidMetrics = <Map<String, num>>[
          <String, num>{'latency_p90_us': 200, 'latency_max_us': 300},
          <String, num>{...frameMetrics, 'unexpected_metric_us': 400},
          <String, num>{
            ...frameMetrics,
            'latency_p50_us': 100,
            'latency_p90_us': 200,
            'latency_max_us': 300,
          },
        ];

        for (final Map<String, num> metrics in invalidMetrics) {
          final String original = jsonEncode(<String, Object?>{
            'scenario': 'browse.scroll',
            'environment': _environment(),
            'metrics': metrics,
          });
          await baseline.writeAsString(original);
          final ProcessResult result = await _run(
            input,
            baseline,
            update: true,
          );
          expect(result.exitCode, isNot(0), reason: 'accepted $metrics');
          expect(await baseline.readAsString(), original);
        }
      },
    );
  });
}

Future<ProcessResult> _run(
  File input,
  File baseline, {
  bool update = false,
  bool pretty = false,
  File? state,
  File? report,
  String? revision,
}) => Process.run(Platform.resolvedExecutable, <String>[
  'run',
  'bin/bench_ui.dart',
  '--input',
  input.path,
  '--baseline',
  baseline.path,
  if (update) '--update',
  if (pretty) '--pretty',
  if (state != null) ...<String>['--device-state', state.path],
  if (report != null) ...<String>['--report', report.path],
  if (revision != null) ...<String>['--revision', revision],
], workingDirectory: Directory.current.path);

Future<void> _writeLatencyInput(File file, List<int> latencyUs) async {
  await file.writeAsString(
    jsonEncode(<String, Object?>{
      'scenario': 'browse.scroll',
      'environment': _environment(),
      'latency_us': latencyUs,
    }),
  );
}

Future<void> _writeActionInput(
  File file,
  List<int> latencyUs, {
  Map<String, Object?> resources = const <String, Object?>{},
}) async {
  await file.writeAsString(
    jsonEncode(<String, Object?>{
      'scenario': 'browse.scroll',
      'environment': _environment(),
      'latency_us': latencyUs,
      ...resources,
      'runs': <Object?>[
        for (final int _ in latencyUs)
          <List<int>>[
            <int>[1000, 2000],
            <int>[2000, 3000],
            <int>[3000, 8000],
            <int>[9000, 1000],
          ],
      ],
    }),
  );
}

Future<void> _writeInput(
  File file,
  List<List<List<int>>> runs, {
  String scenario = 'browse.scroll',
  String device = 'test-device',
  String os = 'test-os',
  String fixture = 'v1',
}) async {
  await file.writeAsString(
    jsonEncode(<String, Object?>{
      'scenario': scenario,
      'environment': _environment(device: device, os: os, fixture: fixture),
      'runs': runs,
    }),
  );
}

Map<String, Object> _environment({
  String device = 'test-device',
  String os = 'test-os',
  String fixture = 'v1',
}) => <String, Object>{
  'device': device,
  'os': os,
  'refresh_hz': 60,
  'viewport': '390x844',
  'renderer': 'test-renderer',
  'fixture': fixture,
  'mode': 'profile',
};

List<List<int>> _samples() => <List<int>>[
  <int>[100, 100],
  <int>[200, 200],
  <int>[300, 300],
  <int>[400, 400],
];
