import 'package:agentctl/src/plan/domain/copy_rules.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/note_id_rules.dart';
import 'package:agentctl/src/plan/domain/note_link_rules.dart';
import 'package:agentctl/src/plan/domain/note_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

List<String> format4Issues(Workspace ws, Plan plan) {
  final List<LinkedNote> notes = specNotes(ws, plan);
  final Map<String, String> bodies = specBodies(ws, plan);
  final String planPath = '${plan.dir}/plan.md';
  return <String>[
    ...noteIssues(plan, notes),
    ...noteIdIssues(ws, plan, notes),
    ...noteLinkIssues(plan, notes, bodies),
    ...copiedLineIssues(plan, notes, bodies),
    ..._oldForm(
      planPath,
      bodies[planPath],
      decisionRowPattern,
      'decisions',
      'a Decisions table row',
    ),
    ..._oldForm(
      plan.requirements,
      bodies[plan.requirements],
      acceptanceBulletPattern,
      'acceptance examples',
      'an inline bullet',
    ),
  ];
}

List<String> _oldForm(
  String path,
  String? body,
  RegExp head,
  String what,
  String form,
) => <String>[
  for (final String line in (body ?? '').split('\n'))
    if (head.firstMatch(line) case final RegExpMatch m?)
      '$path: format 4 keeps $what in notes; ${m[1]} is still $form',
];
