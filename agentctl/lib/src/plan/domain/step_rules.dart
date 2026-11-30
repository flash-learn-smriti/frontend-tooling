import 'dart:convert';

import 'package:agentctl/src/plan/domain/spec.dart';

import '../../workspace/domain/workspace.dart';
import 'spec_text.dart' show markdownSection;
import 'step_size_rules.dart' show maxExemplarLines, runsGoldens;

final _commitSubject = RegExp(
  r'^(feat|fix|refactor|test|docs|chore|perf|style|build)(\([a-z0-9_,-]+\))?!?: \S.*$',
);

List<String> stepIssues(
  Workspace ws,
  Plan plan,
  Step step, {
  required String expectedId,
  bool measure = true,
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

  for (final d in plan.format < 4 ? step.decisions : const <String>[]) {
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
  if (measure) out.addAll(_exemplarIssues(ws, step));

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
    final dir = packageDirs.where(
      (d) =>
          t.file.startsWith('$d/test/') ||
          t.file.startsWith('$d/integration_test/'),
    );
    if (dir.isEmpty) {
      add("test file ${t.file} is not under a listed package's test/");
    } else if (dir.any((d) => t.file.startsWith('$d/integration_test/')) &&
        !dir.any((d) => ws.exists('$d/linux/CMakeLists.txt'))) {
      add('test file ${t.file} needs a package with a linux/ runner');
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
