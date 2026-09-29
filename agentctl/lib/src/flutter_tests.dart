import 'dart:convert';

import 'shell.dart';
import 'workspace.dart';

class TestOutcome {
  TestOutcome(this.name, this.file);

  final String name;

  /// Suite path as the reporter gives it (absolute or package-relative).
  final String file;
  String result = 'running';
  final List<String> errors = [];

  bool get passed => result == 'success';

  /// True when [name] is [caseName] or ends with it after a group prefix.
  bool matches(String caseName) =>
      name == caseName || name.endsWith(' $caseName');

  Map<String, Object?> toJson() => {
    'name': name,
    'file': file,
    'result': result,
    if (errors.isNotEmpty) 'error': errors.first,
  };
}

/// A `flutter test --reporter json` run, parsed.
class TestRun {
  TestRun(this.exitCode, this.tests, this.loadErrors, this.rawTail);

  factory TestRun.parse(ProcResult r) {
    final suites = <int, String>{};
    final byId = <int, TestOutcome>{};
    final loading = <int, TestOutcome>{};
    for (final line in const LineSplitter().convert(r.stdout)) {
      if (!line.startsWith('{')) continue;
      final Object? decoded;
      try {
        decoded = jsonDecode(line);
      } on FormatException {
        continue;
      }
      if (decoded is! Map<String, Object?>) continue;
      switch (decoded['type']) {
        case 'suite':
          final suite = decoded['suite']! as Map<String, Object?>;
          suites[suite['id']! as int] = '${suite['path']}';
        case 'testStart':
          final test = decoded['test']! as Map<String, Object?>;
          final name = '${test['name']}';
          final outcome = TestOutcome(name, suites[test['suiteID']] ?? '');
          (name.startsWith('loading ') ? loading : byId)[test['id']! as int] =
              outcome;
        case 'error':
          final id = decoded['testID'] as int?;
          final t = byId[id] ?? loading[id];
          final message = '${decoded['error']}';
          t?.errors.add(
            message.length > 600 ? '${message.substring(0, 600)}…' : message,
          );
        case 'testDone':
          final id = decoded['testID'] as int?;
          if (decoded['hidden'] == true && !loading.containsKey(id)) {
            byId.remove(id);
            break;
          }
          final t = byId[id] ?? loading[id];
          if (t == null) break;
          t.result = decoded['skipped'] == true
              ? 'skipped'
              : '${decoded['result']}';
      }
    }
    final loadErrors = [
      for (final t in loading.values)
        if (!t.passed) '${t.name}: ${t.errors.join('\n')}',
    ];
    return TestRun(
      r.exitCode,
      byId.values.toList(),
      loadErrors,
      tail(r.output, 80),
    );
  }

  final int exitCode;
  final List<TestOutcome> tests;

  /// Suites that failed to load — almost always a compile error.
  final List<String> loadErrors;
  final String rawTail;

  bool get compiled => loadErrors.isEmpty;
  bool get allPassed =>
      exitCode == 0 &&
      compiled &&
      tests.every((t) => t.passed || t.result == 'skipped');
  List<TestOutcome> get failing =>
      tests.where((t) => !t.passed && t.result != 'skipped').toList();
}

/// Runs [files] (package-relative, empty = the whole package) in [packageDir].
Future<TestRun> runFlutterTests(
  Workspace ws,
  String packageDir, [
  List<String> files = const [],
]) async {
  final r = await ws.run('flutter', [
    'test',
    '--no-pub',
    '--reporter',
    'json',
    '--timeout',
    '60s',
    ...files,
  ], cwd: packageDir);
  return TestRun.parse(r);
}
