import 'dart:convert';
import 'dart:math';

import 'package:agentctl/src/core/dart_source.dart' show stubMarker;
import 'package:agentctl/src/gates/domain/device_tests.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:yaml/yaml.dart';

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

final RegExp _resolution = RegExp(
  'Got socket error trying to find package|Failed host lookup|'
  'version solving failed|Failed to update packages|'
  'Because .* depends on',
);

class TestRun {
  TestRun(this.exitCode, this.tests, this.loadErrors, this.rawTail);

  factory TestRun.parse(ProcResult r) {
    final Map<int, String> suites = <int, String>{};
    final Map<int, TestOutcome> byId = <int, TestOutcome>{};
    final Map<int, TestOutcome> loading = <int, TestOutcome>{};
    bool? doneSuccess;
    for (final String line in const LineSplitter().convert(r.stdout)) {
      if (!line.startsWith('{')) {
        continue;
      }
      final Object? decoded;
      try {
        decoded = jsonDecode(line);
      } on FormatException {
        continue;
      }
      if (decoded is! Map<String, Object?>) {
        continue;
      }
      switch (decoded['type']) {
        case 'done':
          doneSuccess = decoded['success'] == true;
        case 'suite':
          final Map<String, Object?> suite =
              decoded['suite']! as Map<String, Object?>;
          suites[suite['id']! as int] = '${suite['path']}';
        case 'testStart':
          final Map<String, Object?> test =
              decoded['test']! as Map<String, Object?>;
          final String name = '${test['name']}';
          final TestOutcome outcome = TestOutcome(
            name,
            suites[test['suiteID']] ?? '',
          );
          (_isLoadEntry(name) ? loading : byId)[test['id']! as int] = outcome;
        case 'error' || 'print':
          final bool isPrint = decoded['type'] == 'print';
          final String message =
              '${isPrint ? decoded['message'] : decoded['error']}';
          // ponytail: A widget test's `error` only points to the log above, so
          // the real cause is taken from the framework's exception report
          // printed before it.
          if (isPrint && !message.startsWith(_exceptionReport)) {
            break;
          }
          final int? id = decoded['testID'] as int?;
          (byId[id] ?? loading[id])?.errors.add(
            message.length > 600 ? '${message.substring(0, 600)}…' : message,
          );
        case 'testDone':
          final int? id = decoded['testID'] as int?;
          if (decoded['hidden'] == true && !loading.containsKey(id)) {
            byId.remove(id);
            break;
          }
          final TestOutcome? t = byId[id] ?? loading[id];
          if (t == null) {
            break;
          }
          t.result = decoded['skipped'] == true
              ? 'skipped'
              : '${decoded['result']}';
      }
    }
    final List<String> loadErrors = <String>[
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
    return TestRun(
      // ponytail: A process killed after its done event takes its verdict from
      // the reporter, not its exit code.
      r.settled && doneSuccess != null ? (doneSuccess ? 0 : 1) : r.exitCode,
      byId.values.toList(),
      loadErrors,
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

enum FailureKind { stub, harness, assertion, unknown }

final List<({RegExp pattern, String hint})>
harnessErrorPatterns = <({String hint, RegExp pattern})>[
  (
    pattern: RegExp('registerFallbackValue|Bad state: A test tried to use'),
    hint:
        "register the fallback in the package's test/flutter_test_config.dart",
  ),
  (
    pattern: RegExp(
      "MissingStubError|No stub was found|type 'Null' is not a subtype",
    ),
    hint: 'stub the mocked call',
  ),
  (
    pattern: RegExp('is not registered inside GetIt'),
    hint: 'register it in setUp',
  ),
  (
    pattern: RegExp('No (Material)?Localizations( widget)? found'),
    hint: 'add the localization delegates',
  ),
  (
    pattern: RegExp(
      'No Material widget found|No Directionality widget|No MediaQuery',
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
    pattern: RegExp('pumpAndSettle timed out|Test timed out|TimeoutException'),
    hint: 'a timer or animation is still pending; pump a fixed duration',
  ),
  (
    pattern: RegExp('A Timer is still pending'),
    hint: 'cancel the timer or pump past it before the test ends',
  ),
  (
    pattern: RegExp('LateInitializationError'),
    hint: 'initialise the late field in setUp',
  ),
];

final RegExp _assertion = RegExp(
  'Expected:|Actual:|Which:|No matching calls|was not called|TestFailure',
);

FailureKind failureKind(String error) {
  if (error.contains(stubMarker)) {
    return FailureKind.stub;
  }
  if (harnessHint(error) != null) {
    return FailureKind.harness;
  }
  if (_assertion.hasMatch(error)) {
    return FailureKind.assertion;
  }
  return FailureKind.unknown;
}

String? harnessHint(String error) => harnessError(error)?.hint;

({String hint, String line})? harnessError(String error) {
  for (final (:RegExp pattern, :String hint) in harnessErrorPatterns) {
    if (!pattern.hasMatch(error)) {
      continue;
    }
    final List<String> lines = error.split('\n');
    return (
      hint: hint,
      line: lines.firstWhere(pattern.hasMatch, orElse: () => lines.first),
    );
  }
  return null;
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

Future<TestRun> runFlutterTests(
  Workspace ws,
  String packageDir, [
  List<String> files = const <String>[],
]) async {
  final List<String> device = files.where(isIntegrationTest).toList();
  if (device.isEmpty) {
    return _packageTest(ws, packageDir, files, timeout: '60s');
  }
  final List<String> others = files
      .where((String f) => !isIntegrationTest(f))
      .toList();
  final List<TestRun> runs = <TestRun>[
    if (others.isNotEmpty)
      await _packageTest(ws, packageDir, others, timeout: '60s'),
    for (final String f in device) await runDeviceTest(ws, packageDir, f),
  ];
  return combineRuns(runs);
}

Future<TestRun> runPackageTests(
  Workspace ws,
  String packageDir, {
  bool coverage = false,
  int? concurrency,
}) => _packageTest(
  ws,
  packageDir,
  const <String>[],
  coverage: coverage,
  concurrency: concurrency,
);

bool usesFlutter(Workspace ws, String dir) {
  final String pubspec = '$dir/pubspec.yaml';
  if (!ws.exists(pubspec)) {
    return true;
  }
  final Object? yaml;
  try {
    yaml = loadYaml(ws.read(pubspec));
  } on YamlException {
    return true;
  }
  if (yaml is! YamlMap) {
    return true;
  }
  for (final String section in const <String>[
    'dependencies',
    'dev_dependencies',
  ]) {
    final dynamic deps = yaml[section];
    if (deps is! YamlMap) {
      continue;
    }
    for (final dynamic dep in deps.values) {
      if (dep is YamlMap && dep['sdk'] == 'flutter') {
        return true;
      }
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
const int _dartCoverageConcurrency = 2;
const Settle _reporterDone = Settle('"type":"done"');

Future<TestRun> _packageTest(
  Workspace ws,
  String packageDir,
  List<String> files, {
  String? timeout,
  bool coverage = false,
  int? concurrency,
}) async {
  final bool flutter = usesFlutter(ws, packageDir);
  final bool dartCoverage = coverage && !flutter;
  final int? width = dartCoverage
      ? min(concurrency ?? _dartCoverageConcurrency, _dartCoverageConcurrency)
      : concurrency;
  final ProcResult r = await ws.runWithEnv(
    flutter ? 'flutter' : 'dart',
    <String>[
      'test',
      if (flutter) '--no-pub',
      '--reporter',
      'json',
      if (timeout != null) ...<String>['--timeout', timeout],
      if (width != null) '--concurrency=$width',
      if (coverage)
        if (flutter) '--coverage' else '--coverage-path=coverage/lcov.info',
      ...files,
    ],
    cwd: packageDir,
    env: gateTestEnv,
    settle: dartCoverage ? _reporterDone : null,
  );
  return TestRun.parse(r);
}
