part of 'stats_report.dart';

const int _recentLimit = 20;

String _walks(String root, HostFiles files, List<String> errors) {
  final Directory deterministic = files.directory(
    p.join(root, 'build', 'route-walk'),
  );
  final Directory random = files.directory(
    p.join(root, 'build', 'random-walk'),
  );
  return '<h3>Deterministic walks</h3>${_walkRuns(deterministic, files, errors, _deterministicWalk)}'
      '<h3>Random walks</h3>${_walkRuns(random, files, errors, _randomWalk)}';
}

String _walkRuns(
  Directory directory,
  HostFiles files,
  List<String> errors,
  String Function(_WalkRun, HostFiles) render,
) {
  final List<File> recent = _walkMetadata(directory, files);
  if (recent.isEmpty) {
    return _notRun;
  }
  return recent
      .take(_recentLimit)
      .map(
        (File file) => _load(
          file,
          (String text, DateTime time) => render((
            path: file.parent.path,
            time: time,
            data: _object(jsonDecode(text)),
          ), files),
          errors,
        ),
      )
      .join();
}

List<File> _walkMetadata(Directory directory, HostFiles files) {
  if (!directory.existsSync()) {
    return <File>[];
  }
  final List<({File file, DateTime time})> captures =
      <({File file, DateTime time})>[];
  for (final Directory run
      in directory.listSync(followLinks: false).whereType<Directory>()) {
    final File metadata = files.file(p.join(run.path, 'run.json'));
    if (p.basename(run.path).startsWith('run-') && metadata.existsSync()) {
      captures.add((file: metadata, time: metadata.lastModifiedSync()));
    }
  }
  captures.sort((
    ({File file, DateTime time}) a,
    ({File file, DateTime time}) b,
  ) {
    final int order = b.time.compareTo(a.time);
    return order == 0 ? a.file.path.compareTo(b.file.path) : order;
  });
  return <File>[
    for (final ({File file, DateTime time}) capture in captures) capture.file,
  ];
}

typedef _WalkRun = ({String path, DateTime time, _Json data});

bool _interrupted(Object? code) =>
    const <int>{-2, -9, -15, 130, 137, 143}.contains(code);
bool _partialRun(_Json data) =>
    data['exitCode'] == null || _interrupted(data['exitCode']);

String _runOutcome(_Json data, {required bool failed}) =>
    switch (data['exitCode']) {
      null => 'Incomplete (in progress or interrupted)',
      0 => failed ? 'Failed' : 'Passed',
      final int code when _interrupted(code) => 'Interrupted (exit $code)',
      final int code => 'Failed (exit $code)',
      _ => throw const FormatException('expected an integer exitCode or null'),
    };

String _runDetails(_WalkRun run, String summary, String body) =>
    '<details><summary>${_escape(summary)}</summary>${_capture(run.time, run.data)}'
    '<p><small>Capture: ${_escape(p.basename(run.path))}</small></p>$body</details>';

String _deterministicWalk(_WalkRun run, HostFiles files) {
  final String platform = _text(run.data, 'platform');
  final String sizes = _text(run.data, 'sizes');
  final String scope = _text(run.data, 'scope');
  final String mode = _text(run.data, 'mode');
  final List<_WalkCase> cases = _walkCases(run, files);
  final Map<String, int> counts = <String, int>{};
  for (final _WalkCase item in cases) {
    counts.update(item.status, (int count) => count + 1, ifAbsent: () => 1);
  }
  final String outcome = _runOutcome(
    run.data,
    failed: counts.containsKey('Failed'),
  );
  final String counters = <String>[
    for (final String status in <String>[
      'Passed',
      'Failed',
      'Skipped',
      'Incomplete',
    ])
      '${counts[status] ?? 0} ${status.toLowerCase()}',
  ].join(' · ');
  final Set<String> targets = _strings(run.data['targets']);
  final String summary = '$platform · $sizes · $mode · $scope · $outcome';
  return _runDetails(
    run,
    summary,
    '<p>Targets: ${_escape(targets.join(', '))} · Duration: ${_duration(run.data['duration_ms'])}</p>'
    '${cases.isEmpty ? '<p>No case results saved.</p>' : '<p>$counters</p>${_caseTable(cases)}'}',
  );
}

String _duration(Object? value) =>
    value is int && value >= 0 ? '$value ms' : '—';

String _caseTable(List<_WalkCase> cases) => _table(
  <String>['Flow / viewport', 'Status', 'Duration', 'Failure'],
  <String>[
    for (final _WalkCase item in cases)
      _row(<Object?>[
        item.name,
        item.status,
        _duration(item.duration),
        item.error ?? '—',
      ], regression: item.status == 'Failed'),
  ],
);

String _randomWalk(_WalkRun run, HostFiles files) {
  final String platform = _text(run.data, 'platform');
  final String size = _text(run.data, 'size');
  final _Json config = _object(run.data['config']);
  final File trace = files.file(p.join(run.path, 'trace.jsonl'));
  final bool hasTrace = trace.existsSync();
  final (:int walks, :int steps, :String? action, :bool failed) = _randomTrace(
    hasTrace ? trace.readAsStringSync() : '',
    partial: _partialRun(run.data),
  );
  final String outcome = _runOutcome(run.data, failed: failed);
  final Object? mode = run.data['mode'];
  final String command = _rerunRandom(platform, size, mode, config);
  final String summary =
      '$platform · $size · ${mode ?? 'unknown mode'} · seed ${config['seed'] ?? 'unknown'} · $outcome';
  return _runDetails(
    run,
    summary,
    '<p>${hasTrace ? '$walks walks attempted · $steps steps attempted' : 'No trace saved'}'
    '${action == null ? '' : ' · Last attempted action: ${_escape(action)}'}</p>'
    '${command.isEmpty ? '' : '<p>Repeat inputs (POSIX shell): <code>${_escape(command)}</code></p>'}',
  );
}

({int walks, int steps, String? action, bool failed}) _randomTrace(
  String text, {
  required bool partial,
}) {
  final Set<int> walks = <int>{};
  int steps = 0;
  String? action;
  bool failed = false;
  for (final _Json event in _walkEvents(text, partial: partial)) {
    if (event['walk'] case final int walk) {
      walks.add(walk);
    }
    switch (event['type']) {
      case 'walk':
        action = null;
      case 'step':
        steps++;
        action = _actionType(event['action']);
      case 'failure':
        failed = true;
        action = _actionType(event['action']);
    }
  }
  return (walks: walks.length, steps: steps, action: action, failed: failed);
}

String? _actionType(Object? action) => switch (action) {
  <String, Object?>{'type': final String type} => type,
  _ => null,
};

String _rerunRandom(String platform, String size, Object? mode, _Json config) {
  final String? recipe = switch (platform) {
    'desktop' => 'random-walk',
    'web' => 'random-walk-web',
    'android' => 'random-walk-android',
    _ => null,
  };
  if (recipe == null ||
      !<String>['desktop', 'narrow', 'mobile'].contains(size) ||
      config['seed'] is! int) {
    return '';
  }
  return <String>[
    ?const <String, String>{'live': 'LIVE=1', 'offline': 'LIVE=0'}[mode],
    'SIZES=$size',
    'SEED=${config['seed']}',
    for (final (String key, String variable) in <(String, String)>[
      ('maxSteps', 'MAX_STEPS'),
      ('maxWalks', 'MAX_WALKS'),
      ('maxTime', 'MAX_TIME'),
    ])
      if (config[key] case final int value) '$variable=$value',
    'just $recipe',
  ].join(' ');
}

Iterable<_Json> _walkEvents(String text, {required bool partial}) sync* {
  final List<String> lines = const LineSplitter().convert(text);
  final bool partialEnd = partial && !text.endsWith('\n');
  for (int i = 0; i < lines.length; i++) {
    if (lines[i].trim().isEmpty) {
      continue;
    }
    final _Json? event = _walkEvent(
      lines[i],
      i + 1,
      partial: partialEnd && i == lines.length - 1,
    );
    if (event != null) {
      yield event;
    }
  }
}

_Json? _walkEvent(String line, int number, {required bool partial}) {
  try {
    return _object(jsonDecode(line));
  } on FormatException {
    if (partial) {
      return null;
    }
    throw FormatException('invalid JSON event on line $number');
  }
}
