import '../result.dart';
import '../spec.dart';
import '../workspace.dart';

final _commitSubject = RegExp(
  r'^(feat|fix|refactor|test|docs|chore|perf|style|build)(\([a-z0-9_,-]+\))?!?: \S.*$',
);

/// Every problem that would stop the workflow from running [plan] mechanically.
List<String> planIssues(Workspace ws, Plan plan) {
  final issues = [...plan.issues];
  if (plan.chains.isEmpty) issues.add('${plan.dir}: no chains');

  for (final (i, chain) in plan.chains.indexed) {
    if (chain.number != i + 1) {
      issues.add('${chain.dir}: expected chain ${i + 1}, found ${chain.tag}');
    }
    if (chain.steps.isEmpty) issues.add('${chain.dir}: no steps');
    for (final (j, step) in chain.steps.indexed) {
      final expected = '${chain.tag}-${(j + 1).toString().padLeft(2, '0')}';
      final last = j == chain.steps.length - 1;
      issues.addAll(
        stepIssues(ws, plan, step, expectedId: expected, last: last),
      );
    }
  }
  return issues;
}

List<String> stepIssues(
  Workspace ws,
  Plan plan,
  Step step, {
  required String expectedId,
  required bool last,
}) {
  final out = <String>[];
  void add(String m) => out.add('${step.path}: $m');

  step.issues.forEach(add);
  if (step.fields.isEmpty) return out;

  if (step.id != expectedId) add('id "${step.id}" should be "$expectedId"');
  if (!step.path.contains('/$expectedId-')) {
    add('file name does not start with $expectedId');
  }
  if (step.title.isEmpty) add('title is empty');
  if (!tddModes.contains(step.tdd)) {
    add('tdd must be one of ${tddModes.join('|')}');
  }
  if (step.fields['workspace_red_ok'] is! bool) {
    add('workspace_red_ok must be true or false');
  }
  if (last && step.workspaceRedOk) {
    add('last step of a chain must end green (workspace_red_ok: false)');
  }

  final packageDirs = <String>[];
  if (step.packages.isEmpty) add('packages is empty');
  for (final name in step.packages) {
    final dir = ws.packageDir(name);
    if (dir == null) {
      add('unknown package "$name"');
    } else {
      packageDirs.add(dir);
    }
  }

  for (final d in step.decisions) {
    if (!plan.decisions.contains(d)) add('decision $d is not in plan.md');
  }
  for (final r in step.read) {
    if (!ws.exists(r)) add('read: $r does not exist');
  }
  if (step.verify.isEmpty) add('verify has no commands');

  if (!_commitSubject.hasMatch(step.commit)) {
    add('commit "${step.commit}" is not a conventional-commit subject');
  } else if (step.commit.contains('[')) {
    add('commit must not carry a tag — the tooling appends it');
  }

  if (step.fields['tests'] != null && step.fields['tests'] is! List) {
    add('tests must be a list');
  }
  final tests = step.tests;
  if (step.tdd != 'none' && tests.isEmpty) {
    add('tdd: ${step.tdd} needs at least one tests entry');
  }
  final seen = <String>{};
  for (final t in tests) {
    if (!t.file.endsWith('_test.dart')) {
      add('test file ${t.file} is not *_test.dart');
    }
    if (!packageDirs.any((d) => t.file.startsWith('$d/test/'))) {
      add("test file ${t.file} is not under a listed package's test/");
    }
    if (t.cases.isEmpty) add('test file ${t.file} lists no cases');
    for (final c in t.cases) {
      if (c.trim().isEmpty) add('empty case name in ${t.file}');
      if (!seen.add('${t.file}::$c')) add('duplicate case "$c" in ${t.file}');
    }
  }
  if (!RegExp(r'^## Goal', multiLine: true).hasMatch(step.body)) {
    add('body has no "## Goal" section');
  }
  if (!RegExp(r'^## Do\b', multiLine: true).hasMatch(step.body)) {
    add('body has no "## Do" section');
  }
  return out;
}

GateResult planCheck(Workspace ws, String topic) {
  final plan = Plan.load(ws, topic);
  final issues = planIssues(ws, plan);
  final steps = plan.chains.fold(0, (n, c) => n + c.steps.length);
  return GateResult(
    'plan-check',
    ok: issues.isEmpty,
    summary: issues.isEmpty
        ? '${plan.chains.length} chains, $steps steps — plan is well-formed'
        : '${issues.length} problem(s) in the plan',
    data: {'issues': issues},
  );
}
