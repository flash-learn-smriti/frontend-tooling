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
  issues.addAll(goalIssues(ws, plan));
  issues.addAll(runnerIssues(plan));
  issues.addAll(identifierIssues(ws, plan));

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
  if (step.fields.containsKey('runner') &&
      !runnerModes.contains(step.fields['runner'])) {
    add('runner must be one of ${runnerModes.join('|')}');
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
  if (step.tdd == 'characterize' && step.stubs.isNotEmpty) {
    add('tdd: characterize cannot declare stubs');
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
  for (final pattern in step.forbid) {
    try {
      RegExp(pattern);
    } on FormatException catch (e) {
      add('forbid pattern "$pattern" does not compile: ${e.message}');
    }
  }
  if (step.fields['forbid'] != null && step.fields['forbid'] is! List) {
    add('forbid must be a list of regexes');
  }
  for (final (key, files) in [
    ('goldens', step.goldens),
    ('bench', step.bench),
  ]) {
    if (step.fields[key] != null && step.fields[key] is! List) {
      add('$key must be a list of files');
    }
    for (final file in files) {
      final (under, suffix) = key == 'goldens'
          ? ('test/goldens/', '_golden_test.dart')
          : ('benchmark/', '_benchmark.dart');
      if (!file.endsWith(suffix)) add('$key: $file is not *$suffix');
      if (!packageDirs.any((d) => file.startsWith('$d/$under'))) {
        add("$key: $file is not under a listed package's $under");
      }
    }
  }
  if (step.goldens.isNotEmpty && step.tdd == 'none') {
    add('a tdd: none step cannot declare goldens');
  }
  if (!step.isHuman) {
    for (final command in step.verify) {
      if (runsGoldens(command, step.goldens)) {
        add(
          'verify "$command" runs the declared goldens, which only snap '
          're-renders — add --exclude-tags golden or name test paths',
        );
      }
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

final _cdInto = RegExp(r'\bcd\s+(\S+)');
final _flutterTest = RegExp(r'\bflutter\s+test\b(.*)');
const _valueOptions = {'-t', '--tags', '-n', '--name', '--plain-name'};

/// Whether [command] runs `flutter test` over a package's golden tests from
/// [goldens]. Green runs before snap re-renders them, so it would compare
/// against stale images.
bool runsGoldens(String command, List<String> goldens) {
  final dir = _cdInto.firstMatch(command)?[1];
  final args = _flutterTest.firstMatch(command)?[1];
  if (dir == null || args == null) return false;
  if (!goldens.any((g) => g.startsWith('$dir/test/'))) return false;
  final words = args.split(RegExp(r'[\s;&|]+')).where((w) => w.isNotEmpty);
  final paths = <String>[];
  String? previous;
  for (final w in words) {
    final excluded = previous == '-x' || previous == '--exclude-tags';
    final tags = excluded ? w : w.replaceFirst('--exclude-tags=', '');
    if ((excluded || tags != w) && tags.split(',').contains('golden')) {
      return false;
    }
    if (!w.startsWith('-') && !_valueOptions.contains(previous) && !excluded) {
      paths.add(w);
    }
    previous = w;
  }
  return paths.isEmpty ||
      paths.any((path) => path == 'test' || path.startsWith('test/goldens'));
}

/// A chain is run wholly by agents or wholly by hand.
List<String> runnerIssues(Plan plan) => [
  for (final chain in plan.chains)
    if (chain.steps.any((s) => s.isHuman) && chain.steps.any((s) => !s.isHuman))
      '${chain.dir}: mixes runner human and agent steps',
];

final _fencedBlock = RegExp(
  r'^\s*```.*?^\s*```[^\n]*$',
  multiLine: true,
  dotAll: true,
);
final _backticked = RegExp(r'`([^`\n]+)`');
final _identifier = RegExp(r'^[A-Z][a-z0-9]+(?:[A-Z][a-z0-9]*)+$');
final _leadingFrontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

/// A backticked identifier repeated across the spec's bodies needs a note,
/// linked from at least one of them. Specs without a `notes/` folder predate
/// the rule and are exempt.
List<String> identifierIssues(Workspace ws, Plan plan) {
  final notesDir = '${plan.dir}/notes';
  if (!ws.exists(notesDir)) return const [];
  final bodies = <String, String>{
    if (ws.exists(plan.requirements))
      plan.requirements: ws
          .read(plan.requirements)
          .replaceFirst(_leadingFrontmatter, ''),
    if (ws.exists('${plan.dir}/plan.md'))
      '${plan.dir}/plan.md': ws
          .read('${plan.dir}/plan.md')
          .replaceFirst(_leadingFrontmatter, ''),
    for (final chain in plan.chains)
      for (final step in chain.steps) step.path: step.body,
  };
  final files = <String, Set<String>>{};
  bodies.forEach((path, body) {
    for (final m in _backticked.allMatches(body.replaceAll(_fencedBlock, ''))) {
      if (_identifier.hasMatch(m[1]!)) {
        files.putIfAbsent(m[1]!, () => {}).add(path);
      }
    }
  });
  final out = <String>[];
  for (final MapEntry(key: id, value: paths) in files.entries) {
    if (paths.length < 3) continue;
    final snake = snakeCase(id);
    final linked = paths.any(
      (path) => bodies[path]!.contains('[[specs/${plan.topic}/notes/$snake'),
    );
    if (ws.exists('$notesDir/$snake.md') && linked) continue;
    out.add(
      '${plan.dir}: `$id` appears in ${paths.length} files '
      '(${paths.join(', ')}) but no note '
      'specs/${plan.topic}/notes/$snake is linked',
    );
  }
  return out;
}

/// `DeckOptionsModel` → `deck_options_model`, `GitHub` → `git_hub`.
String snakeCase(String identifier) => identifier
    .replaceAll(RegExp(r'(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])'), '_')
    .toLowerCase();

final _goalId = RegExp(r'^G\d+$');

/// Goals are optional for plans written before they existed; once plan.md has
/// a Goals table or any step names a goal, every step must, and each chain's
/// goals must be contiguous runs of steps.
List<String> goalIssues(Workspace ws, Plan plan) {
  final steps = [for (final c in plan.chains) ...c.steps];
  final planDoc = ws.exists('${plan.dir}/plan.md')
      ? ws.read('${plan.dir}/plan.md')
      : '';
  final usesGoals =
      RegExp(r'^## Goals\b', multiLine: true).hasMatch(planDoc) ||
      steps.any((s) => s.goal.isNotEmpty);
  if (!usesGoals) return const [];
  final out = <String>[];
  for (final chain in plan.chains) {
    final seen = <String>{};
    String? previous;
    for (final s in chain.steps) {
      if (s.goal.isEmpty) {
        out.add('${s.path}: goal is missing');
        continue;
      }
      if (!_goalId.hasMatch(s.goal)) {
        out.add('${s.path}: goal "${s.goal}" is not G<n>');
      }
      if (s.goal != previous && !seen.add(s.goal)) {
        out.add('${s.path}: goal ${s.goal} is not contiguous in ${chain.name}');
      }
      previous = s.goal;
    }
  }
  if (!RegExp(r'^## Goals\b', multiLine: true).hasMatch(planDoc)) {
    out.add(
      '${plan.dir}/plan.md: steps name goals but there is no "## Goals" table',
    );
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
