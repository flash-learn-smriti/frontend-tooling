import 'package:agentctl/src/plan/domain/spec.dart';

final RegExp _tagGroup = RegExp(r'\(([^()]*)\)');
final RegExp _tagId = RegExp(r'^[A-Z]{1,3}\d+[a-z]?$');

bool _isTagGroup(String inner) {
  final List<String> items = inner
      .trim()
      .split(RegExp(r'[,\s]+'))
      .where((String s) => s.isNotEmpty)
      .toList();
  return items.isNotEmpty && items.every(_tagId.hasMatch);
}

int _number(String id) => int.parse(id.replaceAll(RegExp(r'\D'), ''));

String? _tagGroupIn(String name) {
  for (final RegExpMatch m in _tagGroup.allMatches(name)) {
    final String inner = m.group(1)!;
    if (_isTagGroup(inner)) {
      return inner;
    }
  }
  return null;
}

List<String> _citationIssues(Step step) {
  final List<String> issues = <String>[];
  for (final TestSpec test in step.tests) {
    for (final String name in test.cases) {
      final String? inner = _tagGroupIn(name);
      if (inner != null) {
        issues.add(
          '${step.path}: case "$name" cites ($inner); '
          'list the id under covers: instead',
        );
      }
    }
  }
  return issues;
}

Set<String> _boundaryCases(Step step) {
  return <String>{
    for (final TestSpec test in step.tests)
      if (test.file.contains('/test/boundary/')) ...test.cases,
  };
}

List<String> _coverIssues(
  Step step,
  Set<String> acceptanceIds,
  Set<String> covered,
) {
  final List<String> issues = <String>[];
  final Set<String> boundaryCases = _boundaryCases(step);
  for (final MapEntry<String, List<String>>(
        key: String id,
        value: List<String> names,
      )
      in step.covers.entries) {
    covered.add(id);
    if (!acceptanceIds.contains(id)) {
      issues.add(
        '${step.path}: covers: $id is not an acceptance example of the spec',
      );
    }
    for (final String name in names) {
      if (!boundaryCases.contains(name)) {
        issues.add(
          '${step.path}: covers: $id names "$name", which is no case of '
          "a test/boundary/ file in this step's tests:",
        );
      }
    }
  }
  return issues;
}

List<String> _uncoveredIssues(
  Plan plan,
  Set<String> acceptanceIds,
  Set<String> covered,
) {
  final List<String> uncovered =
      acceptanceIds.where((String id) => !covered.contains(id)).toList()
        ..sort((String a, String b) {
          final int byNumber = _number(a).compareTo(_number(b));
          return byNumber != 0 ? byNumber : a.compareTo(b);
        });
  return <String>[
    for (final String id in uncovered)
      "${plan.dir}: $id has no boundary case; list one under a step's covers:",
  ];
}

List<String> boundaryCoverIssues(Plan plan, Set<String> acceptanceIds) {
  final List<String> issues = <String>[];
  final Set<String> covered = <String>{};
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      issues
        ..addAll(_citationIssues(step))
        ..addAll(_coverIssues(step, acceptanceIds, covered));
    }
  }
  issues.addAll(_uncoveredIssues(plan, acceptanceIds, covered));
  return issues;
}
