import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/bench_results.dart';
import 'package:agentctl/src/gates/presentation/bench_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

ProcResult _printed(
  Map<String, double> times, {
  int exitCode = 0,
}) => ProcResult(
  exitCode,
  <String>[
    for (final MapEntry<String, double>(:String key, :double value)
        in times.entries)
      jsonEncode(<String, String>{
        'type': 'print',
        'message':
            'BENCH ${jsonEncode(<String, Object>{'name': key, 'us': value})}',
      }),
  ].join('\n'),
  '',
);

void main() {
  late Directory dir;
  late RecordingShell shell;
  late Workspace ws;

  bool isTest(String _, List<String> args) => args.first == 'test';
  File baseline() => File('${dir.path}/packages/a/benchmark/baseline.json');

  setUp(() {
    dir = Directory.systemTemp.createTempSync('bench_gate_');
    File('${dir.path}/packages/a/benchmark/a_benchmark.dart')
        .createSync(recursive: true);
    shell = RecordingShell();
    ws = Workspace(dir.path, shell, files: const IoFileStore());
  });

  tearDown(() => dir.deleteSync(recursive: true));

  test('runs the files of a package one at a time', () async {
    await bench(ws);

    expect(
      shell.calls
          .where(((String, List<dynamic>) c) => c.$2.first == 'test')
          .single
          .$2,
      contains('--concurrency=1'),
    );
  });

  test(
    'writes the median of the runs with their spread and the machine',
    () async {
      shell.onEach(isTest, <ProcResult>[
        _printed(<String, double>{'sort': 100}),
        _printed(<String, double>{'sort': 130}),
        _printed(<String, double>{'sort': 90}),
      ]);
      await bench(ws, writeBaseline: true, runs: 3);

      final BenchBaseline written = BenchBaseline.fromJson(
        jsonDecode(baseline().readAsStringSync()) as Map<String, Object?>,
      );
      expect(written.runs, 3);
      expect(written.machine['os'], Platform.operatingSystem);
      expect(written.benchmarks['sort'], <String, double>{
        'us': 100,
        'us_spread_percent': 40,
      });
    },
  );

  test('a package that failed in one run keeps its baseline', () async {
    baseline().writeAsStringSync('{"sort": 1}');
    shell.onEach(isTest, <ProcResult>[
      _printed(<String, double>{'sort': 100}, exitCode: 1),
      _printed(<String, double>{'sort': 100}),
    ]);
    final GateResult r = await bench(ws, writeBaseline: true, runs: 2);

    expect(r.ok, isFalse);
    expect(baseline().readAsStringSync(), '{"sort": 1}');
  });

  test('names a benchmark that is in the baseline but did not run', () async {
    baseline().writeAsStringSync('{"sort": 100, "gone": 5}');
    shell.on(isTest, _printed(<String, double>{'sort': 150}));
    final GateResult r = await bench(ws);

    expect(r.data['missing'], <String>['packages/a: gone']);
    expect(r.summary, contains('1 slower'));
    expect(r.summary, contains('1 missing'));
  });

  test('says when the baseline is from another machine', () async {
    baseline().writeAsStringSync(
      jsonEncode(
        const BenchBaseline(machine: <String, String>{'cpu': 'another'})
            .toJson(),
      ),
    );
    final GateResult r = await bench(ws);

    expect(r.data['other_machine'], <String>['packages/a']);
  });

  test('benchmarkFiles lists each package and app with its benchmark files, '
      'sorted and without helpers', () async {
    File('${dir.path}/packages/a/benchmark/z/b_benchmark.dart')
        .createSync(recursive: true);
    File('${dir.path}/packages/a/benchmark/notes.md').writeAsStringSync('x');
    File('${dir.path}/packages/c/benchmark/helper.dart')
        .createSync(recursive: true);
    File('${dir.path}/packages/d/lib/x.dart').createSync(recursive: true);
    File('${dir.path}/apps/app/benchmark/x_benchmark.dart')
        .createSync(recursive: true);

    expect(benchmarkFiles(ws), <String, List<String>>{
      'packages/a': <String>[
        'benchmark/a_benchmark.dart',
        'benchmark/z/b_benchmark.dart',
      ],
      'apps/app': <String>['benchmark/x_benchmark.dart'],
    });
  });

  group('the summary and rows', () {
    test('exactly 25% slower is not worse', () async {
      baseline().writeAsStringSync('{"sort": 100}');
      shell.on(isTest, _printed(<String, double>{'sort': 125}));
      final GateResult r = await bench(ws);

      expect(
        r.summary,
        '1 benchmark(s) against the baseline: 0 slower, 0 run more '
        'instructions, 0 use more memory',
      );
    });

    test('past 25% slower is worse', () async {
      baseline().writeAsStringSync('{"sort": 100}');
      shell.on(isTest, _printed(<String, double>{'sort': 126}));
      final GateResult r = await bench(ws);

      expect(
        r.summary,
        '1 benchmark(s) against the baseline: 1 slower, 0 run more '
        'instructions, 0 use more memory',
      );
    });

    test('the baseline spread widens the limit', () async {
      baseline().writeAsStringSync(
        '{"benchmarks": {"sort": {"us": 100, "us_spread_percent": 60}}}',
      );
      shell.on(isTest, _printed(<String, double>{'sort': 150}));
      final GateResult r = await bench(ws);

      expect(r.summary, contains(' 0 slower,'));
    });

    test('a row carries the baseline, the measured time and the rounded '
        'delta', () async {
      baseline().writeAsStringSync('{"sort": 100}');
      shell.on(isTest, _printed(<String, double>{'sort': 150}));
      final GateResult r = await bench(ws);

      final Object? rowValue = (r.data['rows']! as List<Object?>).single;
      final Map<String, Object?> row = rowValue! as Map<String, Object?>;
      expect(row['package'], 'packages/a');
      expect(row['name'], 'sort');
      expect(row['baseline_us'], 100);
      expect(row['us'], 150);
      expect(row['delta_percent'], 50);
      expect(row['worse'], <String>[micros]);
    });

    test('a failed package is named in the summary and details and is not '
        'reported missing', () async {
      baseline().writeAsStringSync('{"gone": 5}');
      shell.on(isTest, const ProcResult(1, '', 'boom'));
      final GateResult r = await bench(ws);

      expect(r.ok, isFalse);
      expect(
        r.summary,
        '0 benchmark(s) against the baseline: 0 slower, 0 run more '
        'instructions, 0 use more memory, 1 package(s) failed',
      );
      expect(r.data['missing'], isEmpty);
      expect(r.data['failed'], <String>['packages/a']);
      expect(r.details, contains('packages/a'));
    });

    test(
      'a clean baseline write reports the run count and fails nothing',
      () async {
        shell.onEach(isTest, <ProcResult>[
          _printed(<String, double>{'sort': 100}),
          _printed(<String, double>{'sort': 100}),
        ]);
        final GateResult r = await bench(ws, writeBaseline: true, runs: 2);

        expect(r.ok, isTrue);
        expect(r.summary, 'baselines written, median of 2 run(s)');
        expect(r.data['failed'], <String>[]);
      },
    );
  });
}
