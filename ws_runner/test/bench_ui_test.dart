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
  });
}

Future<ProcessResult> _run(
  File input,
  File baseline, {
  bool update = false,
  bool pretty = false,
}) => Process.run(Platform.resolvedExecutable, <String>[
  'run',
  'bin/bench_ui.dart',
  '--input',
  input.path,
  '--baseline',
  baseline.path,
  if (update) '--update',
  if (pretty) '--pretty',
], workingDirectory: Directory.current.path);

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
