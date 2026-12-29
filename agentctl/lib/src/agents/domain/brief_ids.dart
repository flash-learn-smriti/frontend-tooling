import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';

Set<String> briefIds(
  Step step,
  String planDoc,
  String requirements, {
  List<LinkedNote> notes = const <LinkedNote>[],
}) {
  final String source = '${step.fields.values.join('\n')}\n${step.body}';
  final Set<String> planIds = _firstGroups(planDoc, decisionRowPattern);
  final Set<String> requirementIds = _firstGroups(
    requirements,
    acceptanceBulletPattern,
  );
  final Set<String> noteIds = <String>{
    for (final LinkedNote note in notes)
      if (note.id case final String id) id,
  };
  return <String>{
    ..._linked(step.decisions, planIds, noteIds),
    ..._linked(citedExamples(source), requirementIds, noteIds),
  };
}

Set<String> _firstGroups(String doc, RegExp pattern) => <String>{
  for (final String line in doc.split('\n'))
    if (pattern.firstMatch(line) case final RegExpMatch m?) m[1]!,
};

Iterable<String> _linked(
  Iterable<String> ids,
  Set<String> sourceIds,
  Set<String> noteIds,
) => ids.where((String id) => sourceIds.contains(id) || noteIds.contains(id));
