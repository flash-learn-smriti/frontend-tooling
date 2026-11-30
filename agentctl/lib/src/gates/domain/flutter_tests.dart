import 'dart:convert';
import 'dart:math';

import 'package:yaml/yaml.dart';

import '../../core/dart_source.dart' show stubMarker;
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/test_paths.dart';
import '../../workspace/domain/workspace.dart';
import 'device_tests.dart';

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

final _resolution = RegExp(
  r'Got socket error trying to find package|Failed host lookup|'
  r'version solving failed|Failed to update packages|'
  r'Because .* depends on',
);

/// A `flutter test` or `dart test --reporter json` run, parsed.
class TestRun {
  TestRun(this.exitCode, this.tests, this.loadErrors, this.rawTail);

  factory TestRun.parse(ProcResult r) {
    final suites = <int, String>{};
    final byId = <int, TestOutcome>{};
    final loading = <int, TestOutcome>{};
    bool? doneSuccess;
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
        case 'done':
          doneSuccess = decoded['success'] == true;
        case 'suite':
          final suite = decoded['suite']! as Map<String, Object?>;
          suites[suite['id']! as int] = '${suite['path']}';
        case 'testStart':
          final test = decoded['test']! as Map<String, Object?>;
          final name = '${test['name']}';
          final outcome = TestOutcome(name, suites[test['suiteID']] ?? '');
          (_isLoadEntry(name) ? loading : byId)[test['id']! as int] = outcome;
        case 'error' || 'print':
          final isPrint = decoded['type'] == 'print';
          final message = '${isPrint ? decoded['message'] : decoded['error']}';
          // A widget test's `error` only says to see the log above: the cause
          // is the framework's exception report, printed before it.
          if (isPrint && !message.startsWith(_exceptionReport)) break;
          final id = decoded['testID'] as int?;
          (byId[id] ?? loading[id])?.errors.add(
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
      // `dart test` resolves packages itself; a run that never reached a test
      // for that is the infrastructure's failure, not a case's.
      if (byId.isEmpty &&
          loading.isEmpty &&
          !r.ok &&
          _resolution.hasMatch(r.output))
        'pub could not resolve the package: ${tail(r.output, 5)}',
    ];
    return TestRun(
      // Killed after its done event: the verdict is the reporter's.
      r.settled && doneSuccess != null ? (doneSuccess ? 0 : 1) : r.exitCode,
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

/// Why a test case failed, judged from its error message alone.
enum FailureKind {
  /// The stub the test-writer left threw: the failure red wants.
  stub,

  /// The test's own setup broke before it reached the behaviour.
  harness,

  /// An expectation or a mock verification failed.
  assertion,

  /// None of the above; red accepts it and reports it for tuning.
  unknown,
}

/// A message that means the test's setup, not its subject, failed, and what
/// fixes it. One line here is one pattern.
final List<({RegExp pattern, String hint})> harnessErrorPatterns = [
  (
    pattern: RegExp(r'registerFallbackValue|Bad state: A test tried to use'),
    hint:
        "register the fallback in the package's test/flutter_test_config.dart",
  ),
  (
    pattern: RegExp(
      r"MissingStubError|No stub was found|type 'Null' is not a subtype",
    ),
    hint: 'stub the mocked call',
  ),
  (
    pattern: RegExp(r'is not registered inside GetIt'),
    hint: 'register it in setUp',
  ),
  (
    pattern: RegExp(r'No (Material)?Localizations( widget)? found'),
    hint: 'add the localization delegates',
  ),
  (
    pattern: RegExp(
      r'No Material widget found|No Directionality widget|No MediaQuery',
    ),
    hint: 'wrap it in the app harness',
  ),
  (
    pattern: RegExp(
      r'ThemeExtension.*\bnull\b|Null check operator used on a null value',
      dotAll: true,
    ),
    hint: 'add the theme extensions the widget reads',
  ),
  (
    pattern: RegExp(
      r'ProviderNotFoundException|BlocProvider\.of\(\) called with a context',
    ),
    hint: 'provide the bloc',
  ),
  (
    pattern: RegExp(r'pumpAndSettle timed out|Test timed out|TimeoutException'),
    hint: 'a timer or animation is still pending; pump a fixed duration',
  ),
  (
    pattern: RegExp(r'A Timer is still pending'),
    hint: 'cancel the timer or pump past it before the test ends',
  ),
  (
    pattern: RegExp(r'LateInitializationError'),
    hint: 'initialise the late field in setUp',
  ),
];

final _assertion = RegExp(
  r'Expected:|Actual:|Which:|No matching calls|was not called|TestFailure',
);

/// First match wins: the stub marker, then the setup patterns, then the
/// assertion phrases.
FailureKind failureKind(String error) {
  if (error.contains(stubMarker)) return FailureKind.stub;
  if (harnessHint(error) != null) return FailureKind.harness;
  if (_assertion.hasMatch(error)) return FailureKind.assertion;
  return FailureKind.unknown;
}

/// The fix for the setup error [error] shows, or null when it is none.
String? harnessHint(String error) => harnessError(error)?.hint;

/// The setup error [error] shows: the fix, and the line that matched (the
/// first line, when the pattern spans several); null when it is none.
({String hint, String line})? harnessError(String error) {
  for (final (:pattern, :hint) in harnessErrorPatterns) {
    if (!pattern.hasMatch(error)) continue;
    final lines = error.split('\n');
    return (
      hint: hint,
      line: lines.firstWhere(pattern.hasMatch, orElse: () => lines.first),
    );
  }
  return null;
}

const _exceptionReport = '══╡ EXCEPTION CAUGHT';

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
  final device = files.where(isIntegrationTest).toList();
  if (device.isEmpty) {
    return _packageTest(ws, packageDir, files, timeout: '60s');
  }
  final others = files.where((f) => !isIntegrationTest(f)).toList();
  final runs = <TestRun>[
    if (others.isNotEmpty)
      await _packageTest(ws, packageDir, others, timeout: '60s'),
    for (final f in device) await runDeviceTest(ws, packageDir, f),
  ];
  return combineRuns(runs);
}

/// Runs every test of the package at [packageDir] as a developer's `flutter
/// test` does, with the runner's own per-test timeout. With [coverage] the
/// run also writes the package's `coverage/lcov.info`.
Future<TestRun> runPackageTests(
  Workspace ws,
  String packageDir, {
  bool coverage = false,
  int? concurrency,
}) => _packageTest(
  ws,
  packageDir,
  const [],
  coverage: coverage,
  concurrency: concurrency,
);

/// Whether the package at [dir] depends on the Flutter SDK. A pubspec that is
/// missing or unreadable counts as Flutter, as every package was before.
bool usesFlutter(Workspace ws, String dir) {
  final pubspec = '$dir/pubspec.yaml';
  if (!ws.exists(pubspec)) return true;
  final Object? yaml;
  try {
    yaml = loadYaml(ws.read(pubspec));
  } on YamlException {
    return true;
  }
  if (yaml is! YamlMap) return true;
  for (final section in const ['dependencies', 'dev_dependencies']) {
    final deps = yaml[section];
    if (deps is! YamlMap) continue;
    for (final dep in deps.values) {
      if (dep is YamlMap && dep['sdk'] == 'flutter') return true;
    }
  }
  return false;
}

/// ponytail: a `dart test` coverage run on test_core 0.6.20 (flutter_test's
/// `test_api` pin holds a fixed one back) can fail to load a suite when the
/// VM service resets its connection, which happens at the default concurrency.
/// That suite's isolate then stays open and the process never exits. So these
/// runs go at most [_dartCoverageConcurrency] wide, and settle on the
/// reporter's done event.
const _dartCoverageConcurrency = 2;
const _reporterDone = Settle('"type":"done"');

Future<TestRun> _packageTest(
  Workspace ws,
  String packageDir,
  List<String> files, {
  String? timeout,
  bool coverage = false,
  int? concurrency,
}) async {
  final flutter = usesFlutter(ws, packageDir);
  final dartCoverage = coverage && !flutter;
  final width = dartCoverage
      ? min(concurrency ?? _dartCoverageConcurrency, _dartCoverageConcurrency)
      : concurrency;
  final r = await ws.runWithEnv(
    flutter ? 'flutter' : 'dart',
    [
      'test',
      if (flutter) '--no-pub',
      '--reporter',
      'json',
      if (timeout != null) ...['--timeout', timeout],
      if (width != null) '--concurrency=$width',
      if (coverage)
        flutter ? '--coverage' : '--coverage-path=coverage/lcov.info',
      ...files,
    ],
    cwd: packageDir,
    env: gateTestEnv,
    settle: dartCoverage ? _reporterDone : null,
  );
  return TestRun.parse(r);
}
