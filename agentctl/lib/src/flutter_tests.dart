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
          (_isLoadEntry(name) ? loading : byId)[test['id']! as int] = outcome;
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

  /// The outcomes of planned case [caseName] in [file] (workspace-relative),
  /// run from the package at [dir]. Names are the runner's, so interpolated
  /// and group-prefixed names match as they do at red.
  Iterable<TestOutcome> hits(String file, String dir, String caseName) => tests
      .where((t) => t.matches(caseName) && file.endsWith(_suffix(t.file, dir)));
}

/// The runner's synthetic `loading <file>.dart` entry, not a user case
/// whose name merely starts with "loading ".
bool _isLoadEntry(String name) =>
    name.startsWith('loading ') && name.endsWith('.dart');

/// Package-relative form of a suite path the reporter printed.
String _suffix(String suitePath, String dir) {
  final normalized = suitePath.replaceAll(r'\', '/');
  final i = normalized.indexOf('$dir/');
  if (i >= 0) return normalized.substring(i);
  final t = normalized.indexOf('test/');
  return t >= 0 ? normalized.substring(t) : normalized;
}

/// The env every gate runs tests with. `CI=false` overrides the gate
/// sandbox's `CI=true`, which would skip the Linux goldens and let them go
/// stale; gates check what a developer's `just test` does.
const gateTestEnv = {'CI': 'false'};

/// Runs [files] (package-relative, empty = the whole package) in [packageDir].
Future<TestRun> runFlutterTests(
  Workspace ws,
  String packageDir, [
  List<String> files = const [],
]) async {
  final r = await ws.runWithEnv(
    'flutter',
    ['test', '--no-pub', '--reporter', 'json', '--timeout', '60s', ...files],
    cwd: packageDir,
    env: gateTestEnv,
  );
  return TestRun.parse(r);
}
