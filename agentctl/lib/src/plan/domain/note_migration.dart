import 'package:agentctl/src/plan/domain/copied_line_links.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/entities/migrated_note.dart';
import 'package:agentctl/src/plan/domain/entities/note_migration.dart';
import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/migrated_docs.dart';
import 'package:agentctl/src/plan/domain/migrated_notes.dart';
import 'package:agentctl/src/plan/domain/old_entries.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _frontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

NoteMigration noteMigration(Workspace ws, Plan plan) {
  if (plan.format >= 4) {
    return const NoteMigration(
      writes: <String, String>{},
      conflicts: <String>[],
    );
  }
  final String planPath = '${plan.dir}/plan.md';
  final String requirements = ws.read(plan.requirements);
  final String planText = ws.read(planPath);
  final List<MigratedNote> examples = <MigratedNote>[
    for (final OldEntry e in oldExamples(requirements))
      migratedNote(plan.topic, e),
  ];
  final List<MigratedNote> decisions = <MigratedNote>[
    for (final OldEntry e in oldDecisions(planText))
      migratedNote(plan.topic, e),
  ];
  final List<MigratedNote> all = <MigratedNote>[...examples, ...decisions];
  String pathOf(MigratedNote n) => '${plan.dir}/notes/${n.name}.md';

  final List<LinkedNote> existing = specNotes(ws, plan);
  final Map<String, String> conflicts = <String, String>{};
  final Map<String, String> ids = <String, String>{
    for (final MigratedNote n in all) n.entry.id: pathOf(n),
  };
  for (final LinkedNote note in existing) {
    final String? target = ids[note.id];
    if (target != null && target != note.path) {
      conflicts[note.path] = '${note.path}: already declares ${note.id}';
    }
  }
  for (final MigratedNote n in all) {
    final String path = pathOf(n);
    if (ws.exists(path) && ws.read(path) != n.content) {
      conflicts[path] = '$path: exists with other content';
    }
  }
  if (conflicts.isNotEmpty) {
    final List<String> keys = conflicts.keys.toList()..sort();
    return NoteMigration(
      writes: const <String, String>{},
      conflicts: <String>[for (final String k in keys) conflicts[k]!],
    );
  }

  final Map<String, String> writes = <String, String>{};
  for (final MigratedNote n in all) {
    final String path = pathOf(n);
    if (!ws.exists(path)) {
      writes[path] = n.content;
    }
  }
  final List<LinkedNote> linked = <LinkedNote>[
    ...existing,
    for (final MigratedNote n in all) LinkedNote.parse(pathOf(n), n.content),
  ];

  void put(String path, String text, String body) {
    final String prefix = text.substring(0, text.length - body.length);
    final String linkedText =
        prefix + linkCopiedLines(body, plan.topic, linked);
    if (!ws.exists(path) || ws.read(path) != linkedText) {
      writes[path] = linkedText;
    }
  }

  final String newRequirements = migratedRequirements(
    requirements,
    plan.topic,
    examples,
  );
  put(
    plan.requirements,
    newRequirements,
    newRequirements.replaceFirst(_frontmatter, ''),
  );
  final String newPlan = migratedPlan(planText, plan.topic, decisions);
  put(planPath, newPlan, newPlan.replaceFirst(_frontmatter, ''));
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      put(step.path, ws.read(step.path), step.body);
    }
  }
  return NoteMigration(writes: writes, conflicts: const <String>[]);
}
