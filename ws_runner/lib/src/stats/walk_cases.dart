part of 'stats_report.dart';

typedef _WalkCase = ({
  String name,
  String status,
  int? duration,
  String? error,
});

List<_WalkCase> _walkCases(_WalkRun run, HostFiles files) {
  if (run.data['platform'] == 'web') {
    return _webCases(files.directory(run.path));
  }
  final File events = files.file(p.join(run.path, 'events.jsonl'));
  return events.existsSync()
      ? _nativeCases(events.readAsStringSync(), partial: _partialRun(run.data))
      : <_WalkCase>[];
}

List<_WalkCase> _webCases(Directory directory) {
  final List<File> files =
      directory
          .listSync(followLinks: false)
          .whereType<File>()
          .where(
            (File file) =>
                p.basename(file.path).startsWith('cases-') &&
                file.path.endsWith('.json'),
          )
          .toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
  return <_WalkCase>[for (final File file in files) ..._webCaseFile(file)];
}

Iterable<_WalkCase> _webCaseFile(File file) =>
    _webCaseRows(jsonDecode(file.readAsStringSync()));

Iterable<_WalkCase> _webCaseRows(Object? data) sync* {
  if (data is! List<Object?>) {
    throw const FormatException('expected an array of web walk cases');
  }
  for (final Object? item in data) {
    final _Json row = _object(item);
    yield (
      name: _text(row, 'name'),
      status: switch (row['status']) {
        'passed' => 'Passed',
        'failed' => 'Failed',
        'skipped' => 'Skipped',
        'incomplete' => 'Incomplete',
        _ => throw const FormatException('invalid web walk case status'),
      },
      duration: _integer(row['duration_ms']),
      error: _message(row['error']),
    );
  }
}

List<_WalkCase> _nativeCases(String text, {required bool partial}) {
  final Map<int, _PendingCase> cases = <int, _PendingCase>{};
  for (final _Json event in _walkEvents(text, partial: partial)) {
    switch (event['type']) {
      case 'testStart':
        final _Json test = _object(event['test']);
        if (test['id'] case final int id) {
          cases[id] = _PendingCase(
            _text(test, 'name'),
            _integer(event['time']),
          );
        }
      case 'error':
        cases[event['testID']]?.error = _message(event['error']);
      case 'testDone':
        cases[event['testID']]?.finish(event);
    }
  }
  return <_WalkCase>[
    for (final _PendingCase item in cases.values)
      if (!item.hidden) item.result,
  ];
}

class _PendingCase {
  _PendingCase(this.name, this.start);

  final String name;
  final int? start;
  String? error;
  bool hidden = false;
  int? end;
  String? status;

  void finish(_Json event) {
    end = _integer(event['time']);
    status = switch (event) {
      <String, Object?>{'skipped': true} => 'Skipped',
      <String, Object?>{'result': 'success'} => 'Passed',
      <String, Object?>{'result': 'error' || 'failure'} => 'Failed',
      _ => 'Incomplete',
    };
    hidden = event['hidden'] == true && status != 'Failed';
  }

  _WalkCase get result => (
    name: name,
    status: status ?? (error == null ? 'Incomplete' : 'Failed'),
    duration: switch ((start, end)) {
      (final int start, final int finish) when finish >= start =>
        finish - start,
      _ => null,
    },
    error: error,
  );
}

int? _integer(Object? value) => value is int ? value : null;

String? _message(Object? error) {
  if (error is! String || error.trim().isEmpty) {
    return null;
  }
  final String first = const LineSplitter().convert(error.trim()).first;
  return first.length > 240 ? '${first.substring(0, 240)}…' : first;
}
