import 'dart:convert';

import '../config.dart';
import '../core/failure_bridge.dart';
import '../dart_source.dart' show isGenerated;
import '../orchestrator/briefs.dart'
    show briefTokens, markdownSection, testWriterBriefTokens;
import '../result.dart';
import '../spec.dart';
import '../workspace.dart';
import '../workspace/data/repositories/config_repository.dart';

final _commitSubject = RegExp(
  r'^(feat|fix|refactor|test|docs|chore|perf|style|build)(\([a-z0-9_,-]+\))?!?: \S.*$',
);

/// Every problem that would stop the workflow from running [plan] mechanically.
List<String> planIssues(
  Workspace ws,
  Plan plan, {
  Budgets? budgets,
  ConfigRepository? config,
}) {
  final issues = [...plan.issues];
  if (plan.chains.isEmpty) issues.add('${plan.dir}: no chains');
  if (plan.format < 2 && ws.exists('${plan.dir}/plan.md')) {
    issues.add(
      '${plan.dir}/plan.md: format 1 plans are retired; set format: 2',
    );
  }
  issues.addAll(runnerIssues(plan));
  issues.addAll(identifierIssues(ws, plan));
  config ??= planConfig(ws);
  config.forbidGlobal().match((f) => issues.add(f.message), (_) {});

  for (final (i, chain) in plan.chains.indexed) {
    if (chain.number != i + 1) {
      issues.add('${chain.dir}: expected chain ${i + 1}, found ${chain.tag}');
    }
    if (chain.steps.isEmpty) issues.add('${chain.dir}: no steps');
    for (final (j, step) in chain.steps.indexed) {
      final expected = '${chain.tag}-${(j + 1).toString().padLeft(2, '0')}';
      issues.addAll(stepIssues(ws, plan, step, expectedId: expected));
      if (!step.isHuman && step.fields.isNotEmpty) {
        issues.addAll(
          sizeIssues(ws, plan, step, budgets ?? config.budgets().orThrow()),
        );
      }
    }
  }
  return issues;
}

/// A step's limits: what keeps it inside one agent run's budget.
const maxCases = 6;
const maxFiles = 3;
const maxDoBullets = 6;

/// Longest test file a step's `exemplar:` may name.
const maxExemplarLines = 200;

/// Whole files a `read:` entry may inline; larger ones name a `#Heading`.
const maxReadFileChars = 8000;

/// A step small enough for one Sonnet run: one package, one test
/// file, a short Do list, file-scoped verify commands, a listed set of `lib/`
/// files, and an implementer brief inside [budgets]' `briefTokens`.
List<String> sizeIssues(Workspace ws, Plan plan, Step step, Budgets budgets) {
  final out = <String>[];
  void add(String m) => out.add('${step.path}: $m');

  if (step.fields.containsKey('goal')) add('format 2 has no goals: drop goal:');
  if (step.packages.length != 1) {
    add('${step.packages.length} packages: a step changes exactly one package');
  }
  if (step.packages.contains('tool/agentctl') && !plan.selfHosting) {
    add('tool/agentctl needs self_hosting: true in requirements.md');
  }

  final tests = step.tests;
  final cases = tests.fold(0, (n, t) => n + t.cases.length);
  if (step.tdd == 'characterize') {
    if (cases > maxCases) add('$cases cases: at most $maxCases');
  } else {
    if (tests.length > 1) add('${tests.length} test files: at most one');
    if (cases > maxCases) add('$cases cases: at most $maxCases');
  }

  final dir = step.packages.length == 1
      ? ws.packageDir(step.packages.single)
      : null;
  final files = step.files;
  if (step.fields['files'] != null && step.fields['files'] is! List) {
    add('files must be a list');
  }
  if (files.isEmpty && step.tdd != 'characterize') {
    add('files: is empty: list the lib/ files the step creates or changes');
  }
  if (files.length > maxFiles) {
    add('${files.length} files: at most $maxFiles hand-written lib/ files');
  }
  for (final file in files) {
    if (dir == _agentctlDir) {
      if (!_isAgentctlSource(file)) {
        add('files: $file is not a hand-written non-test file under $dir');
      }
    } else if (dir != null && !file.startsWith('$dir/lib/')) {
      add("files: $file is not under the package's lib/");
    }
    if (isGenerated(file)) {
      add('files: $file is generated: list the file it is generated from');
    }
  }

  for (final command in step.verify) {
    if (_codegen.hasMatch(command)) {
      add(
        'verify "$command" runs codegen: the implementer runs '
        '`agentctl gen`, verify only checks',
      );
    }
    if (_runsWholeTree(command)) {
      add(
        'verify "$command" runs a whole package or folder: name the test '
        'files',
      );
    }
  }

  final doSection = markdownSection(step.body, 'Do') ?? '';
  final bullets = RegExp(r'^- ', multiLine: true).allMatches(doSection).length;
  if (bullets > maxDoBullets) {
    add('$bullets Do bullets: at most $maxDoBullets');
  }
  if (RegExp(r'^ {4,}- ', multiLine: true).hasMatch(doSection)) {
    add('Do is nested more than one level');
  }
  if (!RegExp(r"^## Don't", multiLine: true).hasMatch(step.body)) {
    add('body has no "## Don\'t" section');
  }

  for (final entry in step.read) {
    if (entry.contains('#') || !ws.exists(entry)) continue;
    final size = ws.read(entry).length;
    if (size > maxReadFileChars) {
      add(
        'read: $entry is $size characters: name the sections it needs '
        '(`$entry#Heading`)',
      );
    }
  }

  if (out.isEmpty) {
    for (final (name, tokens) in [
      ('brief', briefTokens(ws, plan, step, budgets: budgets)),
      (
        'test-writer brief',
        testWriterBriefTokens(ws, plan, step, budgets: budgets),
      ),
    ]) {
      if (tokens > budgets.briefTokens) {
        add(
          '$name is about $tokens tokens, over the ${budgets.briefTokens}-token '
          'budget: split the step or trim its read: and notes',
        );
      }
    }
  }
  return out;
}

const _agentctlDir = 'tool/agentctl';

/// A file `tool/agentctl` steps may list: anything hand-written under it that
/// is not a test or a manifest.
bool _isAgentctlSource(String file) =>
    file.startsWith('$_agentctlDir/') &&
    !file.startsWith('$_agentctlDir/test/') &&
    file != '$_agentctlDir/pubspec.yaml' &&
    file != '$_agentctlDir/analysis_options.yaml';

final _codegen = RegExp(r'\bbuild_runner\b|\bjust\s+(codegen|l10n)\b');

/// Whether [command] runs the whole agentctl suite, or `flutter test` or
/// `dart test` without naming a `.dart` file.
bool _runsWholeTree(String command) {
  if (_agentctlSuite.hasMatch(command)) return true;
  for (final runner in [_flutterTest, _dartTest]) {
    final args = runner.firstMatch(command)?[1];
    if (args != null && _namesNoTestFile(args)) return true;
  }
  return false;
}

bool _namesNoTestFile(String args) {
  final words = args.split(RegExp(r'[\s;&|]+')).where((w) => w.isNotEmpty);
  String? previous;
  var named = false;
  for (final w in words) {
    if (!w.startsWith('-') && !_valueOptions.contains(previous)) {
      if (!w.endsWith('.dart')) return true;
      named = true;
    }
    previous = w;
  }
  return !named;
}

List<String> stepIssues(
  Workspace ws,
  Plan plan,
  Step step, {
  required String expectedId,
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
    final hash = r.indexOf('#');
    final path = hash < 0 ? r : r.substring(0, hash);
    if (!ws.exists(path)) {
      add('read: $path does not exist');
    } else if (hash >= 0 &&
        markdownSection(ws.read(path), r.substring(hash + 1)) == null) {
      add('read: $path has no heading "${r.substring(hash + 1)}"');
    }
  }
  if (step.verify.isEmpty) add('verify has no commands');
  out.addAll(_exemplarIssues(ws, step));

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
  if (step.tdd == 'refactor') {
    for (final (key, declared) in [
      ('tests', step.fields['tests'] != null),
      ('stubs', step.stubs.isNotEmpty),
      ('goldens', step.goldens.isNotEmpty),
      ('passes_at_red', step.passesAtRed.isNotEmpty),
    ]) {
      if (declared) add('tdd: refactor cannot declare $key');
    }
  } else if (step.tdd != 'none' && tests.isEmpty) {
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
  if (step.fields['passes_at_red'] != null &&
      step.fields['passes_at_red'] is! List) {
    add('passes_at_red must be a list of case names');
  } else if (step.passesAtRed.isNotEmpty) {
    final cases = {for (final t in tests) ...t.cases};
    for (final name in step.passesAtRed) {
      if (!cases.contains(name)) {
        add('passes_at_red: "$name" is not a case of this step');
      }
    }
    if (cases.isNotEmpty && cases.every(step.passesAtRed.contains)) {
      add('passes_at_red names every case; at least one must fail at red');
    }
  }
  for (final (key, patterns) in [
    ('forbid', step.forbid),
    ('forbid_tests', step.forbidTests),
  ]) {
    for (final pattern in patterns) {
      try {
        RegExp(pattern);
      } on FormatException catch (e) {
        add('$key pattern "$pattern" does not compile: ${e.message}');
      }
    }
    if (step.fields[key] != null && step.fields[key] is! List) {
      add('$key must be a list of regexes');
    }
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

List<String> _exemplarIssues(Workspace ws, Step step) {
  final raw = step.fields['exemplar'];
  if (raw == null) return const [];
  String m(String text) => '${step.path}: $text';
  if (raw is! String) return [m('exemplar must be one path')];
  final path = raw.trim();
  if (!ws.exists(path)) return [m('exemplar: $path does not exist')];
  if (!path.endsWith('_test.dart')) {
    return [m('exemplar: $path is not *_test.dart')];
  }
  final lines = const LineSplitter().convert(ws.read(path)).length;
  if (lines > maxExemplarLines) {
    return [
      m(
        'exemplar: $path is $lines lines: at most $maxExemplarLines '
        '(pick a shorter test)',
      ),
    ];
  }
  return const [];
}

final _cdInto = RegExp(r'\bcd\s+(\S+)');
final _flutterTest = RegExp(r'\bflutter\s+test\b(.*)');
final _dartTest = RegExp(r'\bdart\s+test\b(.*)');
final _agentctlSuite = RegExp(r'\bjust\s+agentctl-test\b');
const _valueOptions = {
  '-t',
  '--tags',
  '-n',
  '--name',
  '--plain-name',
  '-r',
  '--reporter',
};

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

/// The workspace's `tool/agentctl/config.yaml`.
ConfigRepository planConfig(Workspace ws) =>
    ConfigRepository(ws.abs('tool/agentctl/config.yaml'), files: ws.files);

GateResult planCheck(Workspace ws, String topic) {
  final plan = Plan.load(ws, topic);
  final config = planConfig(ws);
  final issues = planIssues(
    ws,
    plan,
    budgets: config.budgets().orThrow(),
    config: config,
  );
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
