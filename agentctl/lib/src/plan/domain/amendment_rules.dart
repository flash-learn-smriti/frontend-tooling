import 'dart:convert';

import 'package:agentctl/src/plan/domain/changed_lines.dart';
import 'package:agentctl/src/plan/domain/entities/package_deps.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_size_rules.dart' show maxFiles;
import 'package:freezed_annotation/freezed_annotation.dart';

List<String> amendmentPathIssues(
  Plan plan,
  Step disputed,
  Iterable<String> paths,
) {
  final List<Step> steps = plan.chain(disputed.chain).steps;
  final Set<String> allowed = <String>{
    for (final Step s in steps.skip(steps.indexOf(disputed))) s.path,
  };
  final String tag = disputed.chain.toString().padLeft(2, '0');
  return <String>[
    for (final String path in paths)
      if (!allowed.contains(path))
        '$path: not a step file of chain $tag at or after ${disputed.id}',
  ];
}

const Set<String> amendableKeys = <String>{
  'tests',
  'deps',
  'files',
  'passes_at_red',
  'removes',
};

List<String> amendedKeyIssues(Step before, Step after) {
  const DeepCollectionEquality equality = DeepCollectionEquality();
  final Map<String, Object?> b = before.fields;
  final Map<String, Object?> a = after.fields;
  return <String>[
    for (final String key in <String>[
      ...b.keys,
      ...a.keys.where((String k) => !b.containsKey(k)),
    ])
      if (!amendableKeys.contains(key) &&
          (!b.containsKey(key) ||
              !a.containsKey(key) ||
              !equality.equals(b[key], a[key])))
        '${after.path}: amends $key:',
  ];
}

List<String> amendedTestsIssues(Step before, Step after) =>
    const DeepCollectionEquality().equals(
      <String>[for (final TestSpec t in before.tests) t.file],
      <String>[for (final TestSpec t in after.tests) t.file],
    )
    ? <String>[]
    : <String>['${after.path}: amends the test files of tests:'];

List<String> amendedDepsIssues(
  Step before,
  Step after, {
  required bool disputed,
}) {
  if (!disputed) {
    return <String>[];
  }
  final Map<String, PackageDeps> b = before.deps;
  final Map<String, PackageDeps> a = after.deps;
  const DeepCollectionEquality eq = DeepCollectionEquality();
  final bool ok = b.entries.every((MapEntry<String, PackageDeps> e) {
    final PackageDeps now = a[e.key] ?? const PackageDeps();
    return eq.equals(e.value.remove, now.remove) &&
        eq.equals(e.value.upgrade, now.upgrade) &&
        e.value.add.every(now.add.contains);
  });
  final bool newPackagesKeepRemove = a.entries.every(
    (MapEntry<String, PackageDeps> e) =>
        b.containsKey(e.key) ||
        (e.value.remove.isEmpty && e.value.upgrade.isEmpty),
  );
  return ok && newPackagesKeepRemove
      ? <String>[]
      : <String>['${after.path}: amends deps: beyond new add: entries'];
}

List<String> grownListIssues(Step before, Step after) {
  bool dropped(List<String> old, List<String> now) => !old.every(now.contains);
  return <String>[
    if (dropped(before.files, after.files))
      '${after.path}: amends files: beyond new entries',
    if (dropped(before.passesAtRed, after.passesAtRed))
      '${after.path}: amends passes_at_red: beyond new entries',
    if (after.files.length > maxFiles)
      '${after.path}: files: lists ${after.files.length} files, at most $maxFiles',
  ];
}

const int amendLineLimit = 40;

List<String> amendmentIssues(
  Plan plan,
  Step disputed,
  Map<String, String> before,
  Map<String, String> edits,
) {
  final List<String> pathIssues = amendmentPathIssues(
    plan,
    disputed,
    edits.keys,
  );
  final List<String> issues = <String>[...pathIssues];
  int changed = 0;
  for (final MapEntry<String, String>(key: String path, value: String content)
      in edits.entries) {
    final String? old = before[path];
    if (old == null || pathIssues.any((String i) => i.startsWith('$path: '))) {
      continue;
    }
    final Step step = Step.parse(path, content);
    if (step.issues.isNotEmpty) {
      issues.add('$path: does not parse as a step file');
      continue;
    }
    final Step prior = Step.parse(path, old);
    issues.addAll(<String>[
      ...amendedKeyIssues(prior, step),
      ...amendedTestsIssues(prior, step),
      ...amendedDepsIssues(prior, step, disputed: path == disputed.path),
      ...grownListIssues(prior, step),
      ...amendedBodyIssues(prior, step),
    ]);
    changed += changedLines(old, content);
  }
  if (changed > amendLineLimit) {
    issues.add(
      'the amendment changes $changed lines, more than $amendLineLimit',
    );
  }
  return issues;
}

Map<String, List<String>> addedDeps(Step before, Step after) {
  final Map<String, PackageDeps> b = before.deps;
  final Map<String, List<String>> result = <String, List<String>>{};
  for (final MapEntry<String, PackageDeps> e in after.deps.entries) {
    final List<String> old = b[e.key]?.add ?? const <String>[];
    final List<String> fresh = <String>[
      for (final String entry in e.value.add)
        if (!old.contains(entry)) entry,
    ];
    if (fresh.isNotEmpty) {
      result[e.key] = fresh;
    }
  }
  return result;
}

List<String> amendedBodyIssues(Step before, Step after) {
  final List<String> a = const LineSplitter().convert(before.body);
  final List<String> b = const LineSplitter().convert(after.body);
  const DeepCollectionEquality equality = DeepCollectionEquality();
  return <String>[
    if (!equality.equals(_headings(a), _headings(b)))
      '${after.path}: amends the ## headings',
    if (!equality.equals(_aboveHeadings(a), _aboveHeadings(b)))
      '${after.path}: amends the text above ## Goal',
  ];
}

bool _isHeading(String line) => line.startsWith('## ');

List<String> _headings(List<String> lines) => lines.where(_isHeading).toList();

List<String> _aboveHeadings(List<String> lines) =>
    lines.takeWhile((String l) => !_isHeading(l)).toList();

bool isScopeOnlyAmendment(Step before, Step after) {
  const DeepCollectionEquality equality = DeepCollectionEquality();
  const Set<String> scopeKeys = <String>{'files', 'tests', 'removes'};
  final Map<String, Object?> b = before.fields;
  final Map<String, Object?> a = after.fields;
  final Set<String> keys = <String>{...b.keys, ...a.keys};
  final bool othersSame = keys
      .where((String k) => !scopeKeys.contains(k))
      .every(
        (String k) =>
            b.containsKey(k) == a.containsKey(k) && equality.equals(b[k], a[k]),
      );
  bool grew(List<String> old, List<String> now) => old.every(now.contains);
  final bool testsGrew =
      before.tests.length == after.tests.length &&
      <int>[for (int i = 0; i < before.tests.length; i++) i].every((int i) {
        final TestSpec x = before.tests[i];
        final TestSpec y = after.tests[i];
        return x.file == y.file && grew(x.cases, y.cases);
      });
  return othersSame &&
      before.body == after.body &&
      grew(before.files, after.files) &&
      grew(before.removesTests, after.removesTests) &&
      grew(before.removesPonytails, after.removesPonytails) &&
      grew(before.removesFiles, after.removesFiles) &&
      testsGrew;
}
