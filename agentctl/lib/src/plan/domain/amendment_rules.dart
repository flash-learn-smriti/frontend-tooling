import 'dart:convert';

import 'package:agentctl/src/plan/domain/changed_lines.dart';
import 'package:agentctl/src/plan/domain/entities/package_deps.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_size_rules.dart' show maxFiles;
import 'package:freezed_annotation/freezed_annotation.dart';

/// One issue per path in [paths] that is neither [disputed]'s file nor the
/// file of a later step of [disputed]'s chain in [plan].
List<String> amendmentPathIssues(
  Plan plan,
  Step disputed,
  Iterable<String> paths,
) {
  final steps = plan.chain(disputed.chain).steps;
  final allowed = {for (final s in steps.skip(steps.indexOf(disputed))) s.path};
  final tag = disputed.chain.toString().padLeft(2, '0');
  return [
    for (final path in paths)
      if (!allowed.contains(path))
        '$path: not a step file of chain $tag at or after ${disputed.id}',
  ];
}

/// The frontmatter keys an amendment may change; their own rules judge them.
const amendableKeys = {'tests', 'deps', 'files', 'passes_at_red'};

/// One issue per frontmatter key outside [amendableKeys] whose value
/// differs between [before] and [after], or that only one of them has.
List<String> amendedKeyIssues(Step before, Step after) {
  const equality = DeepCollectionEquality();
  final b = before.fields;
  final a = after.fields;
  return [
    for (final key in [...b.keys, ...a.keys.where((k) => !b.containsKey(k))])
      if (!amendableKeys.contains(key) &&
          (!b.containsKey(key) ||
              !a.containsKey(key) ||
              !equality.equals(b[key], a[key])))
        '${after.path}: amends $key:',
  ];
}

/// An issue when the `file:` list of `tests:` differs, in order.
List<String> amendedTestsIssues(Step before, Step after) =>
    const DeepCollectionEquality().equals(
      [for (final t in before.tests) t.file],
      [for (final t in after.tests) t.file],
    )
    ? []
    : ['${after.path}: amends the test files of tests:'];

/// In the [disputed] step, an issue unless `deps:` only gained `add:`
/// entries (`remove:` and `upgrade:` stay); in a later step, none.
List<String> amendedDepsIssues(
  Step before,
  Step after, {
  required bool disputed,
}) {
  if (!disputed) return [];
  final b = before.deps;
  final a = after.deps;
  const eq = DeepCollectionEquality();
  final ok = b.entries.every((e) {
    final now = a[e.key] ?? const PackageDeps();
    return eq.equals(e.value.remove, now.remove) &&
        eq.equals(e.value.upgrade, now.upgrade) &&
        e.value.add.every(now.add.contains);
  });
  final newPackagesKeepRemove = a.entries.every(
    (e) =>
        b.containsKey(e.key) ||
        (e.value.remove.isEmpty && e.value.upgrade.isEmpty),
  );
  return ok && newPackagesKeepRemove
      ? []
      : ['${after.path}: amends deps: beyond new add: entries'];
}

/// Issues when [after] drops an entry [before] has from `files:` or
/// `passes_at_red:`, or lists more than `maxFiles` files.
List<String> grownListIssues(Step before, Step after) {
  bool dropped(List<String> old, List<String> now) => !old.every(now.contains);
  return [
    if (dropped(before.files, after.files))
      '${after.path}: amends files: beyond new entries',
    if (dropped(before.passesAtRed, after.passesAtRed))
      '${after.path}: amends passes_at_red: beyond new entries',
    if (after.files.length > maxFiles)
      '${after.path}: files: lists ${after.files.length} files, '
          'at most $maxFiles',
  ];
}

/// The most lines an amendment may change, over all its edits.
const amendLineLimit = 40;

/// Every issue with [edits] (new content by path) of [disputed] in [plan],
/// given [before] (the current content of each edited path that exists).
List<String> amendmentIssues(
  Plan plan,
  Step disputed,
  Map<String, String> before,
  Map<String, String> edits,
) {
  final pathIssues = amendmentPathIssues(plan, disputed, edits.keys);
  final issues = [...pathIssues];
  var changed = 0;
  for (final MapEntry(key: path, value: content) in edits.entries) {
    final old = before[path];
    if (old == null || pathIssues.any((i) => i.startsWith('$path: '))) {
      continue;
    }
    final step = Step.parse(path, content);
    if (step.issues.isNotEmpty) {
      issues.add('$path: does not parse as a step file');
      continue;
    }
    final prior = Step.parse(path, old);
    issues.addAll([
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

/// The `add:` entries [after] has and [before] lacks, by package, each
/// package's in its own order; a package with none is left out.
Map<String, List<String>> addedDeps(Step before, Step after) {
  final b = before.deps;
  final result = <String, List<String>>{};
  for (final e in after.deps.entries) {
    final old = b[e.key]?.add ?? const <String>[];
    final fresh = [
      for (final entry in e.value.add)
        if (!old.contains(entry)) entry,
    ];
    if (fresh.isNotEmpty) result[e.key] = fresh;
  }
  return result;
}

/// Issues when the body text above the first `## ` heading, or the list of
/// `## ` headings, differs between [before] and [after].
List<String> amendedBodyIssues(Step before, Step after) {
  final a = const LineSplitter().convert(before.body);
  final b = const LineSplitter().convert(after.body);
  const equality = DeepCollectionEquality();
  return [
    if (!equality.equals(_headings(a), _headings(b)))
      '${after.path}: amends the ## headings',
    if (!equality.equals(_aboveHeadings(a), _aboveHeadings(b)))
      '${after.path}: amends the text above ## Goal',
  ];
}

bool _isHeading(String line) => line.startsWith('## ');

List<String> _headings(List<String> lines) => lines.where(_isHeading).toList();

List<String> _aboveHeadings(List<String> lines) =>
    lines.takeWhile((l) => !_isHeading(l)).toList();
