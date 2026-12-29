import 'dart:convert';

import 'package:agentctl/src/workspace/domain/shell.dart';

class TestOutcome {
  TestOutcome(this.name, this.file);

  final String name;

  final String file;
  String result = 'running';
  final List<String> errors = <String>[];

  bool get passed => result == 'success';

  bool matches(String caseName) =>
      name == caseName || name.endsWith(' $caseName');

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'file': file,
    'result': result,
    if (errors.isNotEmpty) 'error': errors.first,
  };
}

_RunEvents _eventsOf(String stdout) {
  final _RunEvents events = _RunEvents();
  for (final String line in const LineSplitter().convert(stdout)) {
    final Map<String, Object?>? event = _decodeEvent(line);
    if (event != null) {
      events.apply(event);
    }
  }
  return events;
}

// ponytail: A process killed after its done event takes its verdict from
// the reporter, not its exit code.
int _verdictExitCode(ProcResult r, bool? doneSuccess) =>
    r.settled && doneSuccess != null ? (doneSuccess ? 0 : 1) : r.exitCode;

final RegExp _resolution = RegExp(
  'Got socket error trying to find package|Failed host lookup|'
  'version solving failed|Failed to update packages|'
  'Because .* depends on',
);

class TestRun {
  TestRun(this.exitCode, this.tests, this.loadErrors, this.rawTail);

  factory TestRun.parse(ProcResult r) {
    final _RunEvents events = _eventsOf(r.stdout);
    return TestRun(
      _verdictExitCode(r, events.doneSuccess),
      events.byId.values.toList(),
      events.loadErrors(r),
      tail(r.output, 80),
    );
  }

  final int exitCode;
  final List<TestOutcome> tests;

  final List<String> loadErrors;
  final String rawTail;

  bool get compiled => loadErrors.isEmpty;
  bool get allPassed =>
      exitCode == 0 &&
      compiled &&
      tests.every((TestOutcome t) => t.passed || t.result == 'skipped');
  List<TestOutcome> get failing => tests
      .where((TestOutcome t) => !t.passed && t.result != 'skipped')
      .toList();

  Iterable<TestOutcome> hits(String file, String dir, String caseName) =>
      tests.where(
        (TestOutcome t) =>
            t.matches(caseName) && file.endsWith(_suffix(t.file, dir)),
      );
}

Map<String, Object?>? _decodeEvent(String line) {
  if (!line.startsWith('{')) {
    return null;
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(line);
  } on FormatException {
    return null;
  }
  return decoded is Map<String, Object?> ? decoded : null;
}

class _RunEvents {
  final Map<int, String> suites = <int, String>{};
  final Map<int, TestOutcome> byId = <int, TestOutcome>{};
  final Map<int, TestOutcome> loading = <int, TestOutcome>{};
  bool? doneSuccess;

  void apply(Map<String, Object?> event) {
    switch (event['type']) {
      case 'done':
        doneSuccess = event['success'] == true;
      case 'suite':
        _suite(event['suite']! as Map<String, Object?>);
      case 'testStart':
        _testStart(event['test']! as Map<String, Object?>);
      case 'error' || 'print':
        _message(event);
      case 'testDone':
        _testDone(event);
    }
  }

  List<String> loadErrors(ProcResult r) => <String>[
    for (final TestOutcome t in loading.values)
      if (!t.passed) '${t.name}: ${t.errors.join('\n')}',
    // ponytail: A run that never reaches a test for `dart test`'s own package
    // resolution counts as an infrastructure failure, not a case failure.
    if (byId.isEmpty &&
        loading.isEmpty &&
        !r.ok &&
        _resolution.hasMatch(r.output))
      'pub could not resolve the package: ${tail(r.output, 5)}',
  ];

  void _suite(Map<String, Object?> suite) {
    suites[suite['id']! as int] = '${suite['path']}';
  }

  void _testStart(Map<String, Object?> test) {
    final String name = '${test['name']}';
    final TestOutcome outcome = TestOutcome(
      name,
      suites[test['suiteID']] ?? '',
    );
    (_isLoadEntry(name) ? loading : byId)[test['id']! as int] = outcome;
  }

  void _message(Map<String, Object?> event) {
    final bool isPrint = event['type'] == 'print';
    final String message = '${isPrint ? event['message'] : event['error']}';
    // ponytail: A widget test's `error` only points to the log above, so
    // the real cause is taken from the framework's exception report
    // printed before it.
    if (isPrint && !message.startsWith(_exceptionReport)) {
      return;
    }
    final int? id = event['testID'] as int?;
    (byId[id] ?? loading[id])?.errors.add(
      message.length > 600 ? '${message.substring(0, 600)}…' : message,
    );
  }

  void _testDone(Map<String, Object?> event) {
    final int? id = event['testID'] as int?;
    if (event['hidden'] == true && !loading.containsKey(id)) {
      byId.remove(id);
      return;
    }
    final TestOutcome? t = byId[id] ?? loading[id];
    if (t == null) {
      return;
    }
    t.result = event['skipped'] == true ? 'skipped' : '${event['result']}';
  }
}

const String _exceptionReport = '══╡ EXCEPTION CAUGHT';

/// ponytail: Matches the runner's synthetic `loading <file>.dart` entry
/// exactly, so a user case named with a `loading ` prefix is not dropped.
bool _isLoadEntry(String name) =>
    name.startsWith('loading ') && name.endsWith('.dart');

String _suffix(String suitePath, String dir) {
  final String normalized = suitePath.replaceAll(r'\', '/');
  final int i = normalized.indexOf('$dir/');
  if (i >= 0) {
    return normalized.substring(i);
  }
  final int t = normalized.indexOf('test/');
  return t >= 0 ? normalized.substring(t) : normalized;
}

/// ponytail: Sets `CI=false` over the sandbox's `CI=true`, because CI mode
/// skips the Linux goldens and lets them go stale.
const Map<String, String> gateTestEnv = <String, String>{'CI': 'false'};
