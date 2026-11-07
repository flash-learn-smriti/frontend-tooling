import '../../workspace/domain/workspace.dart';
import 'copy_rules.dart';
import 'note_id_rules.dart';
import 'note_link_rules.dart';
import 'note_rules.dart';
import 'spec.dart';
import 'spec_notes.dart';
import 'spec_text.dart';

/// Everything `format: 4` adds: the notes hold the decisions and the
/// acceptance examples, and no spec file copies their text.
List<String> format4Issues(Workspace ws, Plan plan) {
  final notes = specNotes(ws, plan);
  final bodies = specBodies(ws, plan);
  final planPath = '${plan.dir}/plan.md';
  return [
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
) => [
  for (final line in (body ?? '').split('\n'))
    if (head.firstMatch(line) case final m?)
      '$path: format 4 keeps $what in notes; ${m[1]} is still $form',
];
