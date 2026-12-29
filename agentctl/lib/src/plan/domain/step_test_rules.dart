import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

class StepTestRules {
  StepTestRules(this.ws, this.step, this.packageDirs, this.out);

  final Workspace ws;
  final Step step;
  final List<String> packageDirs;
  final List<String> out;

  void add(String m) => out.add('${step.path}: $m');

  void check(List<TestSpec> tests) {
    _testShape(tests);
    _testSpecs(tests);
    _passesAtRed(tests);
    _patterns();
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
}
