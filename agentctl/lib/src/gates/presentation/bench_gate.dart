import 'dart:convert';
import 'dart:io' show Platform;

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/bench_results.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

String baselineOf(String dir) => '$dir/benchmark/baseline.json';

Map<String, List<String>> benchmarkFiles(Workspace ws) {
  final Map<String, List<String>> out = <String, List<String>>{};
  for (final String parent in <String>['packages', 'apps']) {
    _collectBenchPackages(ws, parent, out);
  }
  return out;
}

void _collectBenchPackages(
  Workspace ws,
  String parent,
  Map<String, List<String>> out,
) {
  final String root = ws.abs(parent);
  if (ws.files.type(root) != EntryType.directory) {
    return;
  }
  for (final FileEntry pkg in ws.files.list(root).orThrow()) {
    if (pkg.type != EntryType.directory) {
      continue;
    }
    final List<String> files = _benchFiles(ws, pkg.path);
    if (files.isNotEmpty) {
      out['$parent/${p.basename(pkg.path)}'] = files;
    }
  }
}

List<String> _benchFiles(Workspace ws, String pkgPath) {
  final String dir = p.join(pkgPath, 'benchmark');
  if (ws.files.type(dir) != EntryType.directory) {
    return <String>[];
  }
  return <String>[
    for (final FileEntry f in ws.files.list(dir, recursive: true).orThrow())
      if (f.type == EntryType.file && f.path.endsWith('_benchmark.dart'))
        p.relative(f.path, from: pkgPath).replaceAll(r'\', '/'),
  ]..sort();
}

Future<Map<String, String>> benchMachine(Workspace ws) async {
  Future<String> line(String exe, List<String> args) async {
    final ProcResult r = await ws.run(exe, args);
    return r.ok ? r.stdout.trim() : '';
  }

  final String cpu = switch (Platform.operatingSystem) {
    'linux' =>
      RegExp(r'^model name\s*:\s*(.+)$', multiLine: true)
              .firstMatch(await line('cat', <String>['/proc/cpuinfo']))
              ?.group(1) ??
          '',
    'macos' => await line('sysctl', <String>['-n', 'machdep.cpu.brand_string']),
    'windows' => await line('powershell', <String>[
      '-NoProfile',
      '-Command',
      '(Get-CimInstance Win32_Processor).Name',
    ]),
    _ => '',
  };
  final String sdk = HostProfile.current.usesFlutter ? 'flutter' : 'dart';
  final String version =
      RegExp(r'"frameworkVersion":\s*"([^"]+)"|version: (\S+)')
          .firstMatch(
            await line(sdk, <String>[
              '--version',
              if (sdk == 'flutter') '--machine',
            ]),
          )
          ?.groups(<int>[1, 2])
          .nonNulls
          .firstOrNull ??
      '';
  return <String, String>{
    'os': Platform.operatingSystem,
    if (cpu.isNotEmpty) 'cpu': cpu.trim(),
    if (version.isNotEmpty) sdk: version,
  };
}

typedef _Measurements = ({
  Map<String, List<Map<String, BenchMetrics>>> measured,
  Map<String, Object?> errors,
});

Future<GateResult> bench(
  Workspace ws, {
  bool writeBaseline = false,
  int runs = 1,
}) async {
  final Map<String, List<String>> packages = benchmarkFiles(ws);
  final Map<String, String> machine = await benchMachine(ws);
  final _Measurements m = await _measure(ws, packages, runs);
  final Map<String, Map<String, BenchMetrics>> now = _medians(m.measured);
  final String failed = m.errors.isEmpty
      ? ''
      : ', ${m.errors.length} package(s) failed';
  if (writeBaseline) {
    _writeBaselines(ws, now, machine, runs, m.errors);
    return GateResult(
      'bench',
      ok: m.errors.isEmpty,
      summary: 'baselines written, median of $runs run(s)$failed',
      data: <String, Object?>{
        'rows': const <Object>[],
        'failed': m.errors.keys.toList(),
      },
      details: m.errors,
    );
  }
  return _compare(ws, now, machine, m.errors, failed);
}

Future<_Measurements> _measure(
  Workspace ws,
  Map<String, List<String>> packages,
  int runs,
) async {
  final Map<String, List<Map<String, BenchMetrics>>> measured =
      <String, List<Map<String, BenchMetrics>>>{};
  final Map<String, Object?> errors = <String, Object?>{};
  for (int run = 0; run < runs; run++) {
    for (final MapEntry<String, List<String>>(
          key: String dir,
          value: List<String> files,
        )
        in packages.entries) {
      final ProcResult r = await _runPackage(ws, dir, files);
      (measured[dir] ??= <Map<String, BenchMetrics>>[]).add(
        parseBenchmarks(r.stdout),
      );
      if (!r.ok) {
        errors[dir] = tail(r.output, 30);
      }
    }
  }
  return (measured: measured, errors: errors);
}

Map<String, Map<String, BenchMetrics>> _medians(
  Map<String, List<Map<String, BenchMetrics>>> measured,
) => <String, Map<String, BenchMetrics>>{
  for (final MapEntry<String, List<Map<String, BenchMetrics>>>(
        key: String dir,
        value: List<Map<String, BenchMetrics>> results,
      )
      in measured.entries)
    dir: medianOfRuns(results),
};

void _writeBaselines(
  Workspace ws,
  Map<String, Map<String, BenchMetrics>> now,
  Map<String, String> machine,
  int runs,
  Map<String, Object?> errors,
) {
  for (final MapEntry<String, Map<String, BenchMetrics>>(
        key: String dir,
        value: Map<String, BenchMetrics> benchmarks,
      )
      in now.entries) {
    if (!errors.containsKey(dir)) {
      final BenchBaseline baseline = BenchBaseline(
        runs: runs,
        machine: machine,
        benchmarks: benchmarks,
      );
      ws.write(
        baselineOf(dir),
        '${const JsonEncoder.withIndent('  ').convert(baseline.toJson())}\n',
      );
    }
  }
}

Future<ProcResult> _runPackage(Workspace ws, String dir, List<String> files) =>
    ws.run(HostProfile.current.usesFlutter ? 'flutter' : 'dart', <String>[
      'test',
      if (HostProfile.current.usesFlutter) '--no-pub',
      '--concurrency=1',
      '--reporter',
      'json',
      '--timeout',
      '300s',
      ...files,
    ], cwd: dir);

GateResult _compare(
  Workspace ws,
  Map<String, Map<String, BenchMetrics>> now,
  Map<String, String> machine,
  Map<String, Object?> errors,
  String failed,
) {
  final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
  final List<String> missing = <String>[];
  final List<String> otherMachine = <String>[];
  for (final MapEntry<String, Map<String, BenchMetrics>>(
        key: String dir,
        value: Map<String, BenchMetrics> benchmarks,
      )
      in now.entries) {
    final BenchBaseline baseline = _baselineAt(ws, dir);
    if (!baseline.isFrom(machine)) {
      otherMachine.add(dir);
    }
    if (!errors.containsKey(dir)) {
      missing.addAll(_missingBenchmarks(dir, baseline, benchmarks));
    }
    for (final MapEntry<String, BenchMetrics>(
          key: String name,
          value: BenchMetrics metrics,
        )
        in benchmarks.entries) {
      rows.add(<String, Object?>{
        ...benchRow(dir, name, metrics, baseline.benchmarks[name]),
        'baseline_machine_known': baseline.machine.isNotEmpty,
      });
    }
  }
  return GateResult(
    'bench',
    ok: errors.isEmpty,
    summary: _compareSummary(rows, missing, otherMachine, failed),
    data: <String, Object?>{
      'rows': rows,
      'missing': missing,
      'other_machine': otherMachine,
      'machine': machine,
      'failed': errors.keys.toList(),
    },
    details: errors,
  );
}

BenchBaseline _baselineAt(Workspace ws, String dir) =>
    ws.exists(baselineOf(dir))
    ? BenchBaseline.fromJson(
        jsonDecode(ws.read(baselineOf(dir))) as Map<String, Object?>,
      )
    : const BenchBaseline();

List<String> _missingBenchmarks(
  String dir,
  BenchBaseline baseline,
  Map<String, BenchMetrics> benchmarks,
) => <String>[
  for (final String name in baseline.benchmarks.keys)
    if (!benchmarks.containsKey(name)) '$dir: $name',
];

int _worse(List<Map<String, Object?>> rows, String metric) => rows
    .where(
      (Map<String, Object?> r) =>
          (r['worse']! as List<String>).contains(metric),
    )
    .length;

String _compareSummary(
  List<Map<String, Object?>> rows,
  List<String> missing,
  List<String> otherMachine,
  String failed,
) =>
    '${rows.length} benchmark(s) against the baseline: '
    '${_worse(rows, micros)} slower, ${_worse(rows, instructions)} run more instructions, '
    '${_worse(rows, peakRssKb)} use more memory'
    '${missing.isEmpty ? '' : ', ${missing.length} missing'}$failed'
    '${otherMachine.isEmpty ? '' : '; baselines from another machine or SDK: ${otherMachine.join(', ')}'}';
