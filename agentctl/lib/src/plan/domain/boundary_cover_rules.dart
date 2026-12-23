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

List<String> boundaryCoverIssues(Plan plan, Set<String> acceptanceIds) {
  final List<String> issues = <String>[];
  final Set<String> covered = <String>{};
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      for (final TestSpec test in step.tests) {
        for (final String name in test.cases) {
          for (final RegExpMatch m in _tagGroup.allMatches(name)) {
            final String inner = m.group(1)!;
            if (_isTagGroup(inner)) {
              issues.add(
                '${step.path}: case "$name" cites ($inner); '
                'list the id under covers: instead',
              );
              break;
            }
          }
        }
      }
      final Set<String> boundaryCases = <String>{
        for (final TestSpec test in step.tests)
          if (test.file.contains('/test/boundary/')) ...test.cases,
      };
      step.covers.forEach((String id, List<String> names) {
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
      });
    }
  }
  final List<String> uncovered =
      acceptanceIds.where((String id) => !covered.contains(id)).toList()
        ..sort((String a, String b) {
          final int byNumber = _number(a).compareTo(_number(b));
          return byNumber != 0 ? byNumber : a.compareTo(b);
        });
  for (final String id in uncovered) {
    issues.add(
      "${plan.dir}: $id has no boundary case; list one under a step's covers:",
    );
  }
  return issues;
}
