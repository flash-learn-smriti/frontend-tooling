part of 'stats_report.dart';

const String _evidencePath = '$_reportDir/quality-evidence.json';

typedef _Finding = ({String rule, String path, int line, String message});
typedef _Quality = ({String metrics, String critical});

Map<String, Map<(int, String, String), int>> _parseBranches(String text) {
  final Map<String, Map<(int, String, String), int>> sources =
      <String, Map<(int, String, String), int>>{};
  Map<(int, String, String), int>? branches;
  for (final String line in const LineSplitter().convert(text)) {
    if (line.startsWith('SF:')) {
      branches = sources.putIfAbsent(
        p.posix.normalize(line.substring(3).replaceAll(r'\', '/')),
        () => <(int, String, String), int>{},
      );
    } else if (line.startsWith('BRDA:') && branches != null) {
      final ((int, String, String) key, int hits) = _branchRecord(
        line.substring(5),
      );
      branches[key] = (branches[key] ?? 0) + hits;
    }
  }
  return sources;
}

((int, String, String), int) _branchRecord(String data) {
  final List<String> parts = data.split(',');
  final int? number = int.tryParse(parts.first);
  final int? hits = parts.length == 4 ? _branchHits(parts.last) : null;
  if (number == null || number < 1 || hits == null || hits < 0) {
    throw const FormatException('invalid LCOV branch record');
  }
  return ((number, parts[1], parts[2]), hits);
}

int? _branchHits(String field) => field == '-' ? 0 : int.tryParse(field);

Map<String, Object?> _coverageEvidence(String lcov) {
  final Map<String, Map<int, int>> lines = <String, Map<int, int>>{};
  String source = '';
  for (final String line in const LineSplitter().convert(lcov)) {
    if (line.startsWith('SF:')) {
      source = p.posix.normalize(line.substring(3).replaceAll(r'\', '/'));
    } else if (line.startsWith('DA:')) {
      final (int number, int hits) = _lineRecord(line.substring(3));
      final Map<int, int> file = lines.putIfAbsent(source, () => <int, int>{});
      file[number] = (file[number] ?? 0) + hits;
    }
  }
  final Map<String, Map<(int, String, String), int>> branches = _parseBranches(
    lcov,
  );
  return <String, Object?>{
    'lines': <String, Object?>{
      for (final MapEntry<String, Map<int, int>> file in lines.entries)
        file.key: <String, int>{
          for (final MapEntry<int, int> line in file.value.entries)
            '${line.key}': line.value,
        },
    },
    if (branches.values.any((Map<Object, int> file) => file.isNotEmpty))
      'branches': <String, Object?>{
        for (final String file in lines.keys)
          file: _hitsByLine(branches[file] ?? <(int, String, String), int>{}),
      },
  };
}

Map<String, List<int>> _hitsByLine(Map<(int, String, String), int> branches) {
  final Map<String, List<int>> lines = <String, List<int>>{};
  for (final MapEntry<(int, String, String), int> branch in branches.entries) {
    (lines['${branch.key.$1}'] ??= <int>[]).add(branch.value);
  }
  return lines;
}

Future<_Quality> _quality(
  String root,
  HostFiles files,
  List<String> errors,
) async {
  try {
    final Map<String, Object?> evidence = _savedInputs(root, files);
    return evidence.isEmpty
        ? (metrics: _notRun, critical: _notRun)
        : await _measure(root, files, evidence, errors);
  } on FormatException catch (error) {
    errors.add('quality metrics: ${error.message}');
  } on FileSystemException catch (error) {
    errors.add('quality metrics: ${error.message}');
  }
  return (metrics: '<p>Invalid input.</p>', critical: '<p>Invalid input.</p>');
}

Map<String, Object?> _savedInputs(String root, HostFiles files) {
  final File lcov = files.file(p.join(root, 'coverage/lcov.info'));
  final String? criticalPath = HostConfig.load(
    root,
    files: files,
  ).criticalOperations;
  final File? critical = criticalPath == null
      ? null
      : files.file(p.join(root, criticalPath));
  return <String, Object?>{
    if (lcov.existsSync()) ..._coverageEvidence(lcov.readAsStringSync()),
    if (critical != null && critical.existsSync())
      ..._object(jsonDecode(critical.readAsStringSync())),
  };
}

Future<_Quality> _measure(
  String root,
  HostFiles files,
  Map<String, Object?> evidence,
  List<String> errors,
) async {
  final File saved = files.file(p.join(root, _evidencePath));
  await saved.parent.create(recursive: true);
  await saved.writeAsString(jsonEncode(evidence));
  final StringBuffer out = StringBuffer();
  final StringBuffer err = StringBuffer();
  final int status = await runQuality(
    root,
    out: out,
    err: err,
    rules: <String>[
      if (evidence.containsKey('lines')) 'crap',
      if (evidence.containsKey('branches')) 'branch-coverage',
      if (evidence.containsKey('critical')) 'benchmark-coverage',
    ],
    evidence: _evidencePath,
    hostFiles: files,
  );
  if (status == 2) {
    errors.add('quality metrics: ${'$err'.trim()}');
  }
  final List<String> lines = const LineSplitter().convert('$out');
  final List<_Finding> findings = _findings(lines);
  return (
    metrics: evidence.containsKey('lines')
        ? _metrics(evidence, findings, lines)
        : _notRun,
    critical: evidence.containsKey('critical')
        ? _criticalTable(evidence, findings, _benchTimes(root, files))
        : _notRun,
  );
}

List<_Finding> _findings(List<String> lines) {
  final RegExp pattern = RegExp(
    r'^(crap|branch-coverage|benchmark-coverage): (.+?):(\d+): (.*)$',
  );
  return <_Finding>[
    for (final String line in lines)
      if (pattern.firstMatch(line) case final RegExpMatch match)
        (
          rule: match[1]!,
          path: match[2]!,
          line: int.parse(match[3]!),
          message: match[4]!,
        ),
  ];
}

double _score(_Finding finding) =>
    double.parse(RegExp(r'\d+(\.\d+)?').firstMatch(finding.message)?[0] ?? '0');

String _metrics(
  Map<String, Object?> evidence,
  List<_Finding> findings,
  List<String> lines,
) {
  final List<_Finding> crap =
      findings.where((_Finding f) => f.rule == 'crap').toList()
        ..sort((_Finding a, _Finding b) => _score(b).compareTo(_score(a)));
  final List<_Finding> branch =
      findings.where((_Finding f) => f.rule == 'branch-coverage').toList()
        ..sort((_Finding a, _Finding b) => _score(a).compareTo(_score(b)));
  return '${_list(lines.where((String line) => line.contains(': missing evidence: ') && !line.startsWith('mutation')))}'
      '<h3>CRAP over the limit (${crap.length})</h3>${_findingList(crap)}'
      '<h3>Files below the branch coverage limit (${branch.length})</h3>'
      '${evidence.containsKey('branches') ? _findingList(branch) : '<p>No branch data — collect it with COVERAGE=1 on the test run.</p>'}';
}

String _findingList(List<_Finding> findings) => findings.isEmpty
    ? '<p>None.</p>'
    : '<details><summary>Show ${findings.length}</summary>${_table(<String>['Location', 'Finding'], <String>[
        for (final _Finding f in findings) _row(<Object?>['${f.path}:${f.line}', f.message]),
      ])}</details>';

Map<String, num> _benchTimes(String root, HostFiles files) {
  final File bench = files.file(p.join(root, _reportDir, 'bench.json'));
  if (!bench.existsSync()) {
    return <String, num>{};
  }
  final Object? rows = _object(jsonDecode(bench.readAsStringSync()))['rows'];
  return <String, num>{
    if (rows is List<Object?>)
      for (final Object? row in rows)
        if (row case {'name': final String name, 'us': final num us}) name: us,
  };
}

List<_Json> _records(Object? jobs, String path) => switch (jobs) {
  final _Json byPath => switch (byPath[path]) {
    final List<Object?> records => records.map(_object).toList(),
    _ => <_Json>[],
  },
  _ => throw const FormatException('expected operations by source path'),
};

Iterable<(String, _Json)> _operations(Map<String, Object?> evidence) {
  final List<String> paths = _object(evidence['critical']).keys.toList()
    ..sort();
  return paths.expand(
    (String path) => _records(
      evidence['critical'],
      path,
    ).map((_Json operation) => (path, operation)),
  );
}

List<String> _benchNames(_Json record) => switch (record['baseline']) {
  final List<Object?> names => names.cast<String>(),
  _ => <String>[_text(record, 'name')],
};

({bool gap, String html}) _criticalRow(
  (String, _Json) entry,
  Map<String, Object?> evidence,
  List<_Finding> findings,
  Map<String, num> times,
) {
  final (String path, _Json operation) = entry;
  final String name = _text(operation, 'name');
  final List<_Json> benchmarks = _records(
    evidence['benchmarks'],
    path,
  ).where((_Json record) => record['operation'] == name).toList();
  final bool gap = findings.any(
    (_Finding f) =>
        f.rule == 'benchmark-coverage' &&
        f.path == path &&
        f.message.startsWith('$name lacks'),
  );
  final List<String> measured = benchmarks.expand(_benchNames).toList();
  final Iterable<num> found = measured.map((String n) => times[n]).nonNulls;
  return (
    gap: gap,
    html: _row(<Object?>[
      name,
      '$path:${operation['line']}',
      measured.length,
      _number(found.isEmpty ? null : found.reduce(max)),
      _status(operation, benchmarks, gap: gap),
    ], regression: gap),
  );
}

String _criticalTable(
  Map<String, Object?> evidence,
  List<_Finding> findings,
  Map<String, num> times,
) {
  final List<({bool gap, String html})> rows = _operations(evidence)
      .map(
        ((String, _Json) entry) =>
            _criticalRow(entry, evidence, findings, times),
      )
      .toList();
  final List<String> gaps = <String>[
    for (final ({bool gap, String html}) row in rows)
      if (row.gap) row.html,
  ];
  final List<String> covered = <String>[
    for (final ({bool gap, String html}) row in rows)
      if (!row.gap) row.html,
  ];
  return '<p>${rows.length} operations, ${gaps.length} with a gap.</p>'
      '${_table(<String>['Operation', 'Source', 'Benchmarks', 'Slowest (µs)', 'Status'], <String>[...gaps, ...covered])}';
}

String _status(_Json operation, List<_Json> benchmarks, {required bool gap}) {
  if (!gap) {
    return 'Covered';
  }
  if (benchmarks.isEmpty) {
    return 'No benchmark';
  }
  return operation['scales'] == true &&
          !benchmarks.any(
            (_Json record) => switch (record['sizes']) {
              final List<Object?> sizes => sizes.toSet().length > 1,
              _ => false,
            },
          )
      ? 'One size only'
      : 'Setup, determinism or result not verified';
}
