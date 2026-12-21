import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

const String _prefix = 'BENCH ';

const int slowerPercent = 25;

String baselineOf(String dir) => '$dir/benchmark/baseline.json';

Map<String, List<String>> benchmarkFiles(Workspace ws) {
  final Map<String, List<String>> out = <String, List<String>>{};
  for (final String parent in <String>['packages', 'apps']) {
    final String root = ws.abs(parent);
    if (ws.files.type(root) != EntryType.directory) {
      continue;
    }
    for (final FileEntry pkg in ws.files.list(root).orThrow()) {
      if (pkg.type != EntryType.directory) {
        continue;
      }
      final String dir = p.join(pkg.path, 'benchmark');
      if (ws.files.type(dir) != EntryType.directory) {
        continue;
      }
      final List<String> files = <String>[
        for (final FileEntry f in ws.files.list(dir, recursive: true).orThrow())
          if (f.type == EntryType.file && f.path.endsWith('_benchmark.dart'))
            p.relative(f.path, from: pkg.path).replaceAll(r'\', '/'),
      ]..sort();
      if (files.isNotEmpty) {
        out['$parent/${p.basename(pkg.path)}'] = files;
      }
    }
  }
  return out;
}

Map<String, double> parseBenchmarks(String stdout) {
  final Map<String, double> out = <String, double>{};
  for (final String line in const LineSplitter().convert(stdout)) {
    if (!line.startsWith('{')) {
      continue;
    }
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      continue;
    }
    if (event is! Map || event['type'] != 'print') {
      continue;
    }
    final String message = '${event['message']}';
    if (!message.startsWith(_prefix)) {
      continue;
    }
    final Map<String, Object?> result =
        jsonDecode(message.substring(_prefix.length)) as Map<String, Object?>;
    out['${result['name']}'] = (result['us']! as num).toDouble();
  }
  return out;
}

Future<GateResult> bench(Workspace ws, {bool writeBaseline = false}) async {
  final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
  final Map<String, Object?> errors = <String, Object?>{};
  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> files,
      )
      in benchmarkFiles(ws).entries) {
    final ProcResult r = await ws.run(
      HostProfile.current.usesFlutter ? 'flutter' : 'dart',
      <String>[
        'test',
        if (HostProfile.current.usesFlutter) '--no-pub',
        '--reporter',
        'json',
        '--timeout',
        '300s',
        ...files,
      ],
      cwd: dir,
    );
    final Map<String, double> now = parseBenchmarks(r.stdout);
    if (!r.ok) {
      errors[dir] = tail(r.output, 30);
    }
    if (writeBaseline) {
      if (r.ok) {
        ws.write(
          baselineOf(dir),
          '${const JsonEncoder.withIndent('  ').convert(now)}\n',
        );
      }
      continue;
    }
    final Map<String, num> baseline = ws.exists(baselineOf(dir))
        ? (jsonDecode(ws.read(baselineOf(dir))) as Map<String, Object?>)
              .cast<String, num>()
        : const <String, num>{};
    for (final MapEntry<String, double>(key: String name, value: double us)
        in now.entries) {
      final double? before = baseline[name]?.toDouble();
      rows.add(<String, Object?>{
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
  final int slower = rows
      .where(
        (Map<String, Object?> r) =>
            ((r['delta_percent'] as int?) ?? 0) > slowerPercent,
      )
      .length;
  return GateResult(
    'bench',
    ok: errors.isEmpty,
    summary: writeBaseline
        ? 'baselines written${errors.isEmpty ? '' : ', ${errors.length} package(s) failed'}'
        : '${rows.length} benchmark(s), $slower slower than baseline by '
              '> $slowerPercent %${errors.isEmpty ? '' : ', ${errors.length} package(s) failed'}',
    data: <String, Object?>{'rows': rows, 'failed': errors.keys.toList()},
    details: errors,
  );
}
