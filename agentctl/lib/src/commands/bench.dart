import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../result.dart';
import '../shell.dart';
import '../workspace.dart';

/// Line prefix `benchmark()` in `test_support` prints.
const _prefix = 'BENCH ';

/// A slowdown past this is called out in the report. It never fails a gate.
/// Back-to-back runs of unchanged code on the dev machine spread about ±15 %.
const slowerPercent = 25;

String baselineOf(String dir) => '$dir/benchmark/baseline.json';

/// Every package with a `benchmark/` directory, and its benchmark files
/// (package-relative).
Map<String, List<String>> benchmarkFiles(Workspace ws) {
  final out = <String, List<String>>{};
  for (final parent in ['packages', 'apps']) {
    final root = Directory(ws.abs(parent));
    if (!root.existsSync()) continue;
    for (final pkg in root.listSync().whereType<Directory>()) {
      final dir = Directory(p.join(pkg.path, 'benchmark'));
      if (!dir.existsSync()) continue;
      final files = [
        for (final f in dir.listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('_benchmark.dart'))
            p.relative(f.path, from: pkg.path).replaceAll(r'\', '/'),
      ]..sort();
      if (files.isNotEmpty) out['$parent/${p.basename(pkg.path)}'] = files;
    }
  }
  return out;
}

/// Median microseconds per run, by benchmark name, from a
/// `flutter test --reporter json` run.
Map<String, double> parseBenchmarks(String stdout) {
  final out = <String, double>{};
  for (final line in const LineSplitter().convert(stdout)) {
    if (!line.startsWith('{')) continue;
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      continue;
    }
    if (event is! Map || event['type'] != 'print') continue;
    final message = '${event['message']}';
    if (!message.startsWith(_prefix)) continue;
    final result = jsonDecode(message.substring(_prefix.length)) as Map;
    out['${result['name']}'] = (result['us'] as num).toDouble();
  }
  return out;
}

/// Report-only timings: runs every package's benchmarks one package at a
/// time, and compares each median with the committed baseline. With
/// [writeBaseline] (a human's `just bench-baseline`) it rewrites the
/// baselines instead — an agent-written baseline would hide regressions.
Future<GateResult> bench(Workspace ws, {bool writeBaseline = false}) async {
  final rows = <Map<String, Object?>>[];
  final errors = <String, Object?>{};
  for (final MapEntry(key: dir, value: files) in benchmarkFiles(ws).entries) {
    final r = await ws.run('flutter', [
      'test',
      '--no-pub',
      '--reporter',
      'json',
      '--timeout',
      '300s',
      ...files,
    ], cwd: dir);
    final now = parseBenchmarks(r.stdout);
    if (!r.ok) errors[dir] = tail(r.output, 30);
    if (writeBaseline) {
      if (r.ok) {
        ws.write(
          baselineOf(dir),
          '${const JsonEncoder.withIndent('  ').convert(now)}\n',
        );
      }
      continue;
    }
    final baseline = ws.exists(baselineOf(dir))
        ? (jsonDecode(ws.read(baselineOf(dir))) as Map).cast<String, num>()
        : const <String, num>{};
    for (final MapEntry(key: name, value: us) in now.entries) {
      final before = baseline[name]?.toDouble();
      rows.add({
        'package': dir,
        'name': name,
        'baseline_us': before,
        'us': us,
        'delta_percent': before == null || before == 0
            ? null
            : ((us - before) / before * 100).round(),
      });
    }
  }
  final slower = rows
      .where((r) => ((r['delta_percent'] as int?) ?? 0) > slowerPercent)
      .length;
  return GateResult(
    'bench',
    ok: errors.isEmpty,
    summary: writeBaseline
        ? 'baselines written${errors.isEmpty ? '' : ', ${errors.length} package(s) failed'}'
        : '${rows.length} benchmark(s), $slower slower than baseline by '
              '> $slowerPercent %${errors.isEmpty ? '' : ', ${errors.length} package(s) failed'}',
    data: {'rows': rows, 'failed': errors.keys.toList()},
    details: errors,
  );
}
