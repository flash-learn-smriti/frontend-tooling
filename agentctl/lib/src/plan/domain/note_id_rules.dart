import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

List<String> noteIdIssues(Workspace ws, Plan plan, List<LinkedNote> notes) {
  Set<String> declared(String kind) => <String>{
    for (final LinkedNote n in notes)
      if (n.kind == kind && n.id != null) n.id!,
  };
  final Set<String> decisions = declared('decision');
  final Set<String> behaviours = declared('behaviour');
  final List<String> issues = <String>[];
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      issues.addAll(_fileIssues(ws, plan.topic, step, decisions, behaviours));
    }
  }
  return issues;
}

List<String> _fileIssues(
  Workspace ws,
  String topic,
  Step step,
  Set<String> decisions,
  Set<String> behaviours,
) {
  if (!ws.exists(step.path)) {
    return const <String>[];
  }
  return _stepIssues(topic, step, ws.read(step.path), decisions, behaviours);
}

List<String> _stepIssues(
  String topic,
  Step step,
  String text,
  Set<String> decisions,
  Set<String> behaviours,
) => <String>[
  for (final String d in step.decisions)
    if (!decisions.contains(d))
      '${step.path}: decision $d has no note under specs/$topic/notes/',
  for (final String a in _citedInOrder(text))
    if (!behaviours.contains(a))
      '${step.path}: cites $a, which no behaviour note of this spec declares',
];

List<String> _citedInOrder(String text) =>
    citedExamples(text).toList()
      ..sort((String a, String b) => _number(a).compareTo(_number(b)));

int _number(String id) => int.parse(id.substring(1));
