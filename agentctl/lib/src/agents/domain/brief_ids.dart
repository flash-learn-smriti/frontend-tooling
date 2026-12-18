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
  final Set<String> planIds = <String>{
    for (final String line in planDoc.split('\n'))
      if (decisionRowPattern.firstMatch(line) case final RegExpMatch m?) m[1]!,
  };
  final Set<String> requirementIds = <String>{
    for (final String line in requirements.split('\n'))
      if (acceptanceBulletPattern.firstMatch(line) case final RegExpMatch m?)
        m[1]!,
  };
  final Set<String> noteIds = <String>{
    for (final LinkedNote note in notes)
      if (note.id case final String id) id,
  };
  return <String>{
    for (final String id in step.decisions)
      if (planIds.contains(id) || noteIds.contains(id)) id,
    for (final String id in citedExamples(source))
      if (requirementIds.contains(id) || noteIds.contains(id)) id,
  };
}
