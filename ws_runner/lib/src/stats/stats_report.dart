import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/commands/quality_command.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

part 'quality_stats.dart';
part 'walk_cases.dart';
part 'walk_stats.dart';

typedef _Json = Map<String, Object?>;
typedef _Counts = ({int hit, int total});

const String _reportDir = 'build/quality-stats';
const String _notRun = '<p>Not run — no data saved.</p>';

Future<int> runStats(
  String root, {
  HostFiles files = const IoHostFiles(),
}) async {
  final List<String> errors = <String>[];
  String load(String path, String Function(String, DateTime) render) =>
      _load(files.file(p.join(root, path)), render, errors);

  final String workspace = load('coverage/lcov.info', _coverage);
  final int priorErrors = errors.length;
  final String app = load('$_reportDir/coverage-app/lcov.info', _coverage);
  final bool annotatedApp =
      app != _notRun &&
      errors.length == priorErrors &&
      files
          .file(p.join(root, _reportDir, 'coverage-app', 'index.html'))
          .existsSync();
  final String bench = load('$_reportDir/bench.json', _benchmarks);
  final List<String> ui = _profiles(
    files.directory(p.join(root, _reportDir, 'ui')),
    errors,
  );
  final String walks = _walks(root, files, errors);
  final _Quality quality = await _quality(root, files, errors);
  final File report = files.file(p.join(root, _reportDir, 'index.html'));
  await report.parent.create(recursive: true);
  await report.writeAsString(
    _page((
      workspace: workspace,
      app: app,
      annotatedApp: annotatedApp,
      bench: bench,
      ui: ui,
      walks: walks,
      metrics: quality.metrics,
      critical: quality.critical,
    ), errors),
  );
  stdout.writeln('Quality stats: ${report.path}');
  return errors.isEmpty ? 0 : 1;
}

String _load(
  File file,
  String Function(String, DateTime) render,
  List<String> errors,
) {
  try {
    if (!file.existsSync()) {
      return _notRun;
    }
    return render(file.readAsStringSync(), file.lastModifiedSync());
  } on FormatException catch (error) {
    errors.add('${file.path}: ${error.message}');
  } on FileSystemException catch (error) {
    errors.add('${file.path}: ${error.message}');
  }
  return '<p>Invalid capture.</p>';
}

List<String> _profiles(Directory directory, List<String> errors) =>
    _profileFiles(directory)
        .map((File file) => _load(file, _profile, errors))
        .toList();

List<File> _profileFiles(Directory directory) => directory.existsSync()
    ? (directory
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((File file) => file.path.endsWith('.json'))
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path)))
    : <File>[];

String _page(
  ({
    String workspace,
    String app,
    bool annotatedApp,
    String bench,
    List<String> ui,
    String walks,
    String metrics,
    String critical,
  })
  sections,
  List<String> errors,
) {
  final (
    :String workspace,
    :String app,
    :bool annotatedApp,
    :String bench,
    :List<String> ui,
    :String walks,
    :String metrics,
    :String critical,
  ) = sections;
  final String appLink = annotatedApp
      ? '<p><a href="coverage-app/index.html">Annotated app coverage</a></p>'
      : '';
  return '''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Quality stats</title><style>
body{font:16px system-ui,sans-serif;max-width:75rem;margin:auto;padding:1rem;color:#222}
section{margin:2rem 0}table{border-collapse:collapse;width:100%;margin:.5rem 0 1rem}
th,td{padding:.4rem .6rem;text-align:left;border-bottom:1px solid #ccc;overflow-wrap:anywhere}
th{background:#eee}.regression{background:#ffe3de}.warning{background:#fff4cf;padding:.5rem}
summary{cursor:pointer;padding:.35rem 0}nav a{margin-right:1rem}small{color:#555}
</style></head><body><h1>Quality stats</h1>
<p>Saved captures may be from different runs or commits.</p>
<nav><a href="#coverage">Coverage</a><a href="#metrics">CRAP and branches</a><a href="#critical">Critical operations</a><a href="#benchmarks">Benchmarks</a><a href="#ui">UI profiling</a><a href="#walks">Route walks</a></nav>
${errors.isEmpty ? '' : '<aside class="warning"><h2>Input warnings</h2>${_list(errors)}</aside>'}
<section id="coverage"><h2>Line coverage</h2><h3>Workspace LCOV</h3>$workspace
<h3>App-only LCOV</h3>$appLink$app</section>
<section id="metrics"><h2>CRAP and branch coverage</h2><p>Computed now from the saved workspace LCOV against the current sources.</p>$metrics</section>
<section id="critical"><h2>Critical operations to benchmark</h2>$critical</section>
<section id="benchmarks"><h2>Benchmarks</h2>$bench</section>
<section id="ui"><h2>UI profiling</h2>${ui.isEmpty ? _notRun : ui.join()}</section>
<section id="walks"><h2>Route walks</h2>$walks</section>
</body></html>
''';
}

Map<String, Map<int, bool>> _parseLcov(String text) {
  final Map<String, Map<int, bool>> sources = <String, Map<int, bool>>{};
  Map<int, bool>? lines;
  for (final String line in const LineSplitter().convert(text)) {
    if (line.startsWith('SF:')) {
      final String path = line.substring(3).replaceAll(r'\', '/');
      if (path.isEmpty) {
        throw const FormatException('empty source path');
      }
      lines = sources.putIfAbsent(p.posix.normalize(path), () => <int, bool>{});
    } else if (line == 'end_of_record') {
      lines = null;
    } else if (line.startsWith('DA:')) {
      if (lines == null) {
        throw const FormatException('LCOV line record outside a source');
      }
      final (int number, int hits) = _lineRecord(line.substring(3));
      lines[number] = lines[number] == true || hits > 0;
    }
  }
  if (sources.isEmpty) {
    throw const FormatException('no LCOV source records');
  }
  return sources;
}

(int, int) _lineRecord(String data) {
  final List<String> parts = data.split(',');
  final int? line = int.tryParse(parts.first);
  final int? hit = parts.length >= 2 ? int.tryParse(parts[1]) : null;
  if (line == null || line < 1 || hit == null || hit < 0) {
    throw const FormatException('invalid LCOV line record');
  }
  return (line, hit);
}

String _coverage(String text, DateTime time) {
  final Map<String, Map<int, bool>> sources = _parseLcov(text);
  final Map<String, Map<String, _Counts>> packages =
      <String, Map<String, _Counts>>{};
  for (final String source in sources.keys.toList()..sort()) {
    final String package = source.split('/lib/').first;
    final Map<int, bool> data = sources[source]!;
    (packages[package == source ? '(root)' : package] ??=
        <String, _Counts>{})[source] = (
      hit: data.values.where((bool hit) => hit).length,
      total: data.length,
    );
  }
  final _Counts total = _counts(
    packages.values.expand((Map<String, _Counts> files) => files.values),
  );
  final Map<String, _Counts> branches = <String, _Counts>{
    for (final MapEntry<String, Map<(int, String, String), int>> file
        in _parseBranches(text).entries)
      if (file.value.isNotEmpty)
        file.key: (
          hit: file.value.values.where((int hits) => hits > 0).length,
          total: file.value.length,
        ),
  };
  final _Counts totalBranches = _counts(branches.values);
  return '${_capture(time)}<p>Total: ${_coverageLabel(total)}${totalBranches.total == 0 ? '' : ' · ${_percent(totalBranches)} (${totalBranches.hit} / ${totalBranches.total} branches)'}</p>'
      '${packages.entries.map((MapEntry<String, Map<String, _Counts>> package) => _package(package, branches)).join()}';
}

String _package(
  MapEntry<String, Map<String, _Counts>> entry,
  Map<String, _Counts> branches,
) =>
    '<details><summary>${_escape(entry.key)}: ${_coverageLabel(_counts(entry.value.values))}</summary>'
    '${_table(<String>['File', 'Lines hit / total', 'Coverage', 'Branch coverage'], <String>[
      for (final MapEntry<String, _Counts> file in entry.value.entries) _row(<Object?>[file.key, '${file.value.hit} / ${file.value.total}', _percent(file.value), _percent(branches[file.key] ?? (hit: 0, total: 0))]),
    ])}</details>';

_Counts _counts(Iterable<_Counts> values) => values.fold(
  (hit: 0, total: 0),
  (_Counts sum, _Counts n) =>
      (hit: sum.hit + n.hit, total: sum.total + n.total),
);

String _coverageLabel(_Counts n) =>
    '${_percent(n)} (${n.hit} / ${n.total} lines)';
String _percent(_Counts n) =>
    n.total == 0 ? '—' : '${(100 * n.hit / n.total).toStringAsFixed(1)}%';

String _benchmarks(String text, DateTime time) {
  final _Json capture = _object(jsonDecode(text));
  final Object? rows = capture['rows'];
  if (rows is! List<Object?>) {
    throw const FormatException('expected benchmark rows');
  }
  final Set<String> failed = _strings(capture['failed']);
  final Set<String> foreign = _strings(capture['other_machine']);
  final List<String> regressions = <String>[];
  final List<String> results = <String>[];
  for (final Object? value in rows) {
    final _Json row = _object(value);
    final String package = _text(row, 'package');
    final String name = _text(row, 'name');
    final String? problem = _benchProblem(
      row,
      failed: failed.contains(package),
      foreign: foreign.contains(package),
    );
    for (final _BenchMetric metric in _benchMetrics(row)) {
      final (bool regression, String html) = _benchRow(
        package,
        name,
        metric,
        problem,
      );
      (regression ? regressions : results).add(html);
    }
  }
  final _Json machine = _optionalObject(capture['machine']);
  return '${capture['stale'] == true ? '<p class="warning">The last benchmark attempt failed; showing the previous successful capture.</p>' : ''}'
      '${_capture(time, capture)}'
      '${machine.isEmpty ? '' : '<p>${_escape(_describe(machine))}</p>'}'
      '${_list(<String>[for (final String item in failed) 'Failed: $item', for (final String item in _strings(capture['missing'])) 'Not run: $item'])}'
      '${_table(<String>['Package', 'Benchmark', 'Metric', 'Current', 'Baseline', 'Change', 'Status'], <String>[...regressions, ...results])}';
}

(bool, String) _benchRow(
  String package,
  String name,
  _BenchMetric metric,
  String? problem,
) {
  final String status = _benchStatus(metric, problem);
  final bool regression = status == 'Regression';
  return (
    regression,
    _row(<Object?>[
      package,
      name,
      metric.label,
      _number(metric.now),
      _number(problem == null ? metric.old : null),
      _changePercent(problem == null ? metric.change : null),
      status,
    ], regression: regression),
  );
}

typedef _BenchMetric = ({
  String label,
  Object now,
  Object? old,
  Object? change,
  bool worse,
});

Iterable<_BenchMetric> _benchMetrics(_Json row) sync* {
  final _Json current = _optionalObject(row['metrics']);
  final _Json baseline = _optionalObject(row['baseline_metrics']);
  final Set<String> worse = _strings(row['worse']);
  for (final (String key, String label, String delta)
      in const <(String, String, String)>[
        ('us', 'Time (µs)', 'delta_percent'),
        ('instructions', 'Instructions', 'instructions_delta_percent'),
        ('peak_rss_kb', 'Peak memory (KiB)', 'peak_rss_kb_delta_percent'),
      ]) {
    final Object? now = current[key] ?? (key == 'us' ? row['us'] : null);
    if (now != null) {
      yield (
        label: label,
        now: now,
        old: baseline[key] ?? (key == 'us' ? row['baseline_us'] : null),
        change: row[delta],
        worse: worse.contains(key),
      );
    }
  }
}

String? _benchProblem(
  _Json row, {
  required bool failed,
  required bool foreign,
}) => failed
    ? 'Failed run'
    : foreign || row['baseline_machine_known'] == false
    ? 'Not comparable'
    : null;

String _benchStatus(_BenchMetric metric, String? problem) {
  if (problem == 'Failed run') {
    return problem!;
  }
  if (metric.old == null && metric.change == null) {
    return 'No baseline';
  }
  if (problem != null || metric.change == null) {
    return 'Not comparable';
  }
  return metric.worse ? 'Regression' : 'Comparable';
}

String _profile(String text, DateTime time) {
  final _Json capture = _object(jsonDecode(text));
  final String scenario = _text(capture, 'scenario');
  final _Json env = _object(capture['environment']);
  final _Json metrics = _object(capture['metrics']);
  final _Json baseline = _optionalObject(capture['baseline_metrics']);
  final _Json deltas = _optionalObject(capture['deltas']);
  final String comparison = _text(capture, 'comparison');
  final String status = switch (comparison) {
    'comparable' => 'Comparable',
    'no baseline' => 'No baseline',
    'not comparable' => 'Not comparable',
    _ => throw const FormatException('invalid UI comparison status'),
  };
  final bool comparable = comparison == 'comparable';
  final _Json state = _optionalObject(capture['device_state']);
  final bool warm = <String>['before', 'after'].any(
    (String key) => switch (_optionalObject(state[key])['thermal_status']) {
      final num n when n > 0 => true,
      _ => false,
    },
  );
  final _Json hardware = <String, Object?>{...env}..remove('device');
  final String device = _text(env, 'device');
  final List<String> rows = <String>[
    for (final MapEntry<String, Object?> m in metrics.entries)
      _row(<Object?>[
        m.key,
        _number(m.value),
        _number(comparable ? baseline[m.key] : null),
        _number(comparable ? deltas[m.key] : null, signed: true),
      ]),
  ];
  return '<details><summary>${_escape(scenario)} · ${_escape(device)} · $status</summary>'
      '${_capture(time, capture)}<p>${_escape(_describe(hardware))}</p>'
      '${warm ? '<p class="warning">Thermal status elevated during capture.</p>' : ''}'
      '${_table(<String>['Metric', 'Current', 'Baseline', 'Change'], rows)}</details>';
}

_Json _object(Object? value) => value is _Json
    ? value
    : throw const FormatException('expected JSON object');
_Json _optionalObject(Object? value) =>
    value == null ? const <String, Object?>{} : _object(value);
String _text(_Json object, String key) => switch (object[key]) {
  final String value when value.isNotEmpty => value,
  _ => throw FormatException('expected $key'),
};
Set<String> _strings(Object? value) => switch (value) {
  null => <String>{},
  final List<Object?> values
      when values.every((Object? value) => value is String) =>
    values.cast<String>().toSet(),
  _ => throw const FormatException('expected list of strings'),
};
String _changePercent(Object? value) =>
    value == null ? '—' : '${_number(value, signed: true)}%';
String _number(Object? value, {bool signed = false}) => switch (value) {
  final num n when n.isFinite =>
    '${signed && n > 0 ? '+' : ''}${n == n.round() ? n.round() : n.toStringAsFixed(2)}',
  null => '—',
  _ => throw const FormatException('expected numeric metric'),
};
String _describe(_Json values) => values.entries
    .map((MapEntry<String, Object?> e) => '${e.key}: ${e.value}')
    .join(' · ');
String _capture(DateTime time, [_Json capture = const <String, Object?>{}]) =>
    '<p><small>Revision: ${_escape(capture['revision'] ?? 'unknown')} · '
    'Captured: ${_escape(capture['captured_at'] ?? '${time.toUtc().toIso8601String()} (file time)')}</small></p>';
String _escape(Object? value) => const HtmlEscape().convert('$value');
String _list(Iterable<String> items) => items.isEmpty
    ? ''
    : '<ul>${items.map((String item) => '<li>${_escape(item)}</li>').join()}</ul>';
String _row(List<Object?> values, {bool regression = false}) =>
    '<tr${regression ? ' class="regression"' : ''}>${values.map((Object? value) => '<td>${_escape(value)}</td>').join()}</tr>';
String _table(List<String> headers, List<String> rows) => rows.isEmpty
    ? _notRun
    : '<table><thead><tr>${headers.map((String header) => '<th scope="col">$header</th>').join()}</tr></thead><tbody>${rows.join()}</tbody></table>';
