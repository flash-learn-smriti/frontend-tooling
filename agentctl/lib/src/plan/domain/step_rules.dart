import 'dart:convert';

import 'package:agentctl/src/plan/domain/carries_rules.dart';
import 'package:agentctl/src/plan/domain/lessons/goldens_declared_rule.dart'
    show isGoldensNoneWithReason;
import 'package:agentctl/src/plan/domain/postcondition_rules.dart';
import 'package:agentctl/src/plan/domain/removes_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart' show markdownSection;
import 'package:agentctl/src/plan/domain/step_size_rules.dart'
    show maxExemplarLines, runsGoldens;
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _commitSubject = RegExp(
  r'^(feat|fix|refactor|test|docs|chore|perf|style|build)(\([a-z0-9_,-]+\))?!?: \S.*$',
);

List<String> stepIssues(
  Workspace ws,
  Plan plan,
  Step step, {
  required String expectedId,
  bool measure = true,
}) {
  final _StepRules rules = _StepRules(ws, plan, step)
    ..check(expectedId, measure);
  return rules.out;
}

class _StepRules {
  _StepRules(this.ws, this.plan, this.step);

  final Workspace ws;
  final Plan plan;
  final Step step;
  final List<String> out = <String>[];
  final List<String> packageDirs = <String>[];

  void add(String m) => out.add('${step.path}: $m');

  void check(String expectedId, bool measure) {
    step.issues.forEach(add);
    if (step.fields.isEmpty) {
      return;
    }
    _identity(expectedId);
    _packages();
    _decisions();
    _reads();
    if (step.verify.isEmpty) {
      add('verify has no commands');
    }
    if (measure) {
      out.addAll(_exemplarIssues(ws, step));
    }
    _commit();
    final List<TestSpec> tests = step.tests;
    _testShape(tests);
    _testSpecs(tests);
    _passesAtRed(tests);
    _patterns();
    _goldensAndBench();
    _goldenRuns();
    _body();
  }

  void _identity(String expectedId) {
    if (step.id != expectedId) {
      add('id "${step.id}" should be "$expectedId"');
    }
    if (!step.path.contains('/$expectedId-')) {
      add('file name does not start with $expectedId');
    }
    if (step.title.isEmpty) {
      add('title is empty');
    }
    if (!tddModes.contains(step.tdd)) {
      add('tdd must be one of ${tddModes.join('|')}');
    }
    if (step.fields.containsKey('runner') &&
        !runnerModes.contains(step.fields['runner'])) {
      add('runner must be one of ${runnerModes.join('|')}');
    }
    removesShapeIssues(step).forEach(add);
    carriesIssues(ws, plan, step).forEach(add);
  }

  void _packages() {
    if (step.packages.isEmpty) {
      add('packages is empty');
    }
    for (final String name in step.packages) {
      final String? dir = ws.packageDir(name);
      if (dir == null) {
        add('unknown package "$name"');
      } else {
        packageDirs.add(dir);
      }
    }
    postconditionIssues(step, packageDirs).forEach(add);
    for (final String name in _repeatedPackages()) {
      add('packages lists "$name" twice');
    }
  }

  Iterable<String> _repeatedPackages() {
    final Object? listed = step.fields['packages'];
    if (listed is! List) {
      return const <String>[];
    }
    final List<String> names = <String>[for (final Object? p in listed) '$p'];
    return names
        .where((String n) => names.indexOf(n) != names.lastIndexOf(n))
        .toSet();
  }

  void _decisions() {
    for (final String d
        in plan.format < 4 ? step.decisions : const <String>[]) {
      if (!plan.decisions.contains(d)) {
        add('decision $d is not in plan.md');
      }
    }
  }

  void _reads() {
    for (final String r in step.read) {
      _readIssue(r);
    }
  }

  void _readIssue(String r) {
    final int hash = r.indexOf('#');
    final String path = hash < 0 ? r : r.substring(0, hash);
    if (!ws.exists(path)) {
      add('read: $path does not exist');
      return;
    }
    if (hash >= 0 &&
        markdownSection(ws.read(path), r.substring(hash + 1)) == null) {
      add('read: $path has no heading "${r.substring(hash + 1)}"');
    }
  }

  void _commit() {
    if (!_commitSubject.hasMatch(step.commit)) {
      add('commit "${step.commit}" is not a conventional-commit subject');
    } else if (step.commit.contains('[')) {
      add('commit must not carry a tag — the tooling appends it');
    }
  }

  void _testShape(List<TestSpec> tests) {
    if (step.fields['tests'] != null && step.fields['tests'] is! List) {
      add('tests must be a list');
    }
    if (step.tdd == 'characterize' && step.stubs.isNotEmpty) {
      add('tdd: characterize cannot declare stubs');
    }
    if (step.tdd == 'refactor') {
      _refactorDeclarations();
    } else if (step.tdd != 'none' && tests.isEmpty) {
      add('tdd: ${step.tdd} needs at least one tests entry');
    }
  }

  void _refactorDeclarations() {
    for (final (String key, bool declared) in <(String, bool)>[
      ('tests', step.fields['tests'] != null),
      ('stubs', step.stubs.isNotEmpty),
      ('goldens', step.goldens.isNotEmpty),
      ('passes_at_red', step.passesAtRed.isNotEmpty),
    ]) {
      if (declared) {
        add('tdd: refactor cannot declare $key');
      }
    }
  }

  void _testSpecs(List<TestSpec> tests) {
    final Set<String> seen = <String>{};
    for (final TestSpec t in tests) {
      _testSpec(t, seen);
    }
  }

  void _testSpec(TestSpec t, Set<String> seen) {
    if (!t.file.endsWith('_test.dart')) {
      add('test file ${t.file} is not *_test.dart');
    }
    _testLocation(t.file);
    if (t.cases.isEmpty) {
      add('test file ${t.file} lists no cases');
    }
    for (final String c in t.cases) {
      if (c.trim().isEmpty) {
        add('empty case name in ${t.file}');
      }
      if (!seen.add('${t.file}::$c')) {
        add('duplicate case "$c" in ${t.file}');
      }
    }
  }

  void _testLocation(String file) {
    final Iterable<String> dir = packageDirs.where(
      (String d) =>
          file.startsWith('$d/test/') ||
          file.startsWith('$d/integration_test/'),
    );
    if (dir.isEmpty) {
      add("test file $file is not under a listed package's test/");
      return;
    }
    final bool integration = dir.any(
      (String d) => file.startsWith('$d/integration_test/'),
    );
    if (integration &&
        !dir.any((String d) => ws.exists('$d/linux/CMakeLists.txt'))) {
      add('test file $file needs a package with a linux/ runner');
    }
  }

  void _passesAtRed(List<TestSpec> tests) {
    if (step.fields['passes_at_red'] != null &&
        step.fields['passes_at_red'] is! List) {
      add('passes_at_red must be a list of case names');
      return;
    }
    if (step.passesAtRed.isEmpty) {
      return;
    }
    final Set<String> cases = <String>{
      for (final TestSpec t in tests) ...t.cases,
    };
    for (final String name in step.passesAtRed) {
      if (!cases.contains(name)) {
        add('passes_at_red: "$name" is not a case of this step');
      }
    }
    if (cases.isNotEmpty && cases.every(step.passesAtRed.contains)) {
      add('passes_at_red names every case; at least one must fail at red');
    }
  }

  void _patterns() {
    for (final (String key, List<String> patterns) in <(String, List<String>)>[
      ('forbid', step.forbid),
      ('forbid_tests', step.forbidTests),
    ]) {
      for (final String pattern in patterns) {
        _patternCompiles(key, pattern);
      }
      if (step.fields[key] != null && step.fields[key] is! List) {
        add('$key must be a list of regexes');
      }
    }
  }

  void _patternCompiles(String key, String pattern) {
    try {
      RegExp(pattern);
    } on FormatException catch (e) {
      add('$key pattern "$pattern" does not compile: ${e.message}');
    }
  }

  void _goldensAndBench() {
    for (final (String key, List<String> files) in <(String, List<String>)>[
      ('goldens', step.goldens),
      ('bench', step.bench),
    ]) {
      if (_isMalformedList(key, step.fields[key])) {
        add('$key must be a list of files');
      }
      for (final String file in files) {
        _artifactFile(key, file);
      }
    }
  }

  bool _isMalformedList(String key, Object? value) {
    if (value == null || value is List) {
      return false;
    }
    return !(key == 'goldens' && isGoldensNoneWithReason(value));
  }

  void _artifactFile(String key, String file) {
    final (String under, String suffix) = key == 'goldens'
        ? ('test/goldens/', '_golden_test.dart')
        : ('benchmark/', '_benchmark.dart');
    if (!file.endsWith(suffix)) {
      add('$key: $file is not *$suffix');
    }
    if (!packageDirs.any((String d) => file.startsWith('$d/$under'))) {
      add("$key: $file is not under a listed package's $under");
    }
  }

  void _goldenRuns() {
    if (step.goldens.isNotEmpty && step.tdd == 'none') {
      add('a tdd: none step cannot declare goldens');
    }
    if (step.isHuman) {
      return;
    }
    for (final String command in step.verify) {
      if (runsGoldens(command, step.goldens)) {
        add(
          'verify "$command" runs the declared goldens, which only snap '
          're-renders — add --exclude-tags golden or name test paths',
        );
      }
    }
  }

  void _body() {
    if (!RegExp('^## Goal', multiLine: true).hasMatch(step.body)) {
      add('body has no "## Goal" section');
    }
    if (!RegExp(r'^## Do\b', multiLine: true).hasMatch(step.body)) {
      add('body has no "## Do" section');
    }
  }
}

List<String> _exemplarIssues(Workspace ws, Step step) {
  final Object? raw = step.fields['exemplar'];
  if (raw == null) {
    return const <String>[];
  }
  String m(String text) => '${step.path}: $text';
  if (raw is! String) {
    return <String>[m('exemplar must be one path')];
  }
  final String path = raw.trim();
  if (!ws.exists(path)) {
    return <String>[m('exemplar: $path does not exist')];
  }
  if (!path.endsWith('_test.dart')) {
    return <String>[m('exemplar: $path is not *_test.dart')];
  }
  final int lines = const LineSplitter().convert(ws.read(path)).length;
  if (lines > maxExemplarLines) {
    return <String>[
      m(
        'exemplar: $path is $lines lines: at most $maxExemplarLines '
        '(pick a shorter test)',
      ),
    ];
  }
  return const <String>[];
}
