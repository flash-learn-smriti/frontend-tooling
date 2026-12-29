import 'dart:math';

import 'package:agentctl/src/core/dart_source.dart' show stubMarker;
import 'package:agentctl/src/gates/domain/device_tests.dart';
import 'package:agentctl/src/gates/domain/test_run.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:yaml/yaml.dart';

export 'package:agentctl/src/gates/domain/test_run.dart';

part 'flutter_tests_patterns.dart';

enum FailureKind { stub, harness, assertion, unknown }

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

bool isTestSide(String error) =>
    failureKind(error) == FailureKind.harness &&
    testSidePatterns.any((RegExp pattern) => pattern.hasMatch(error));

bool isTestSideCase(TestOutcome t) =>
    t.errors.isNotEmpty && t.errors.every(isTestSide);

bool isTestSideLoadError(String loadError) {
  final List<String> paths = <String>[
    for (final RegExpMatch m in _analyzerDiagnostic.allMatches(loadError))
      m.group(1)!,
  ];
  return paths.isNotEmpty && paths.every(_underTestDir.hasMatch);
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

Future<TestRun> runFlutterTests(
  Workspace ws,
  String packageDir, [
  List<String> files = const <String>[],
]) async {
  final List<String> device = files.where(isIntegrationTest).toList();
  if (device.isEmpty) {
    return _packageTest(
      ws,
      packageDir,
      files,
      const _TestOptions(timeout: '60s'),
    );
  }
  final List<String> others = files
      .where((String f) => !isIntegrationTest(f))
      .toList();
  final List<TestRun> runs = <TestRun>[
    if (others.isNotEmpty)
      await _packageTest(
        ws,
        packageDir,
        others,
        const _TestOptions(timeout: '60s'),
      ),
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
  _TestOptions(coverage: coverage, concurrency: concurrency),
);

bool usesFlutter(Workspace ws, String dir) {
  final String pubspec = '$dir/pubspec.yaml';
  if (!ws.exists(pubspec)) {
    return true;
  }
  final Object? yaml = _loadPubspec(ws.read(pubspec));
  return yaml is! YamlMap || _declaresFlutter(yaml);
}

Object? _loadPubspec(String text) {
  try {
    return loadYaml(text);
  } on YamlException {
    return null;
  }
}

bool _declaresFlutter(YamlMap yaml) {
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
/// runs go at most two suites wide, and settle on the reporter's done event.
const int _dartCoverageConcurrency = 2;
const Settle _reporterDone = Settle('"type":"done"');

class _TestOptions {
  const _TestOptions({this.timeout, this.coverage = false, this.concurrency});

  final String? timeout;
  final bool coverage;
  final int? concurrency;
}

Future<TestRun> _packageTest(
  Workspace ws,
  String packageDir,
  List<String> files,
  _TestOptions options,
) async {
  final bool flutter = usesFlutter(ws, packageDir);
  final bool coverage = options.coverage;
  final String? timeout = options.timeout;
  final int? concurrency = options.concurrency;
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
