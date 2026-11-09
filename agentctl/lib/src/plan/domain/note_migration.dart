import '../../workspace/domain/workspace.dart';
import 'copied_line_links.dart';
import 'entities/linked_note.dart';
import 'entities/migrated_note.dart';
import 'entities/note_migration.dart';
import 'migrated_docs.dart';
import 'migrated_notes.dart';
import 'old_entries.dart';
import 'spec.dart';
import 'spec_notes.dart';

final _frontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

/// Every file migrating [plan] would write, or the conflicts that refuse it.
NoteMigration noteMigration(Workspace ws, Plan plan) {
  if (plan.format >= 4) return const NoteMigration(writes: {}, conflicts: []);
  final planPath = '${plan.dir}/plan.md';
  final requirements = ws.read(plan.requirements);
  final planText = ws.read(planPath);
  final examples = [
    for (final e in oldExamples(requirements)) migratedNote(plan.topic, e),
  ];
  final decisions = [
    for (final e in oldDecisions(planText)) migratedNote(plan.topic, e),
  ];
  final all = [...examples, ...decisions];
  String pathOf(MigratedNote n) => '${plan.dir}/notes/${n.name}.md';

  final existing = specNotes(ws, plan);
  final conflicts = <String, String>{};
  final ids = {for (final n in all) n.entry.id: pathOf(n)};
  for (final note in existing) {
    final target = ids[note.id];
    if (target != null && target != note.path) {
      conflicts[note.path] = '${note.path}: already declares ${note.id}';
    }
  }
  for (final n in all) {
    final path = pathOf(n);
    if (ws.exists(path) && ws.read(path) != n.content) {
      conflicts[path] = '$path: exists with other content';
    }
  }
  if (conflicts.isNotEmpty) {
    final keys = conflicts.keys.toList()..sort();
    return NoteMigration(
      writes: const {},
      conflicts: [for (final k in keys) conflicts[k]!],
    );
  }

  final writes = <String, String>{};
  for (final n in all) {
    final path = pathOf(n);
    if (!ws.exists(path)) writes[path] = n.content;
  }
  final linked = [
    ...existing,
    for (final n in all) LinkedNote.parse(pathOf(n), n.content),
  ];

  void put(String path, String text, String body) {
    final prefix = text.substring(0, text.length - body.length);
    final linkedText = prefix + linkCopiedLines(body, plan.topic, linked);
    if (!ws.exists(path) || ws.read(path) != linkedText) {
      writes[path] = linkedText;
    }
  }

  final newRequirements = migratedRequirements(
    requirements,
    plan.topic,
    examples,
  );
  put(
    plan.requirements,
    newRequirements,
    newRequirements.replaceFirst(_frontmatter, ''),
  );
  final newPlan = migratedPlan(planText, plan.topic, decisions);
  put(planPath, newPlan, newPlan.replaceFirst(_frontmatter, ''));
  for (final chain in plan.chains) {
    for (final step in chain.steps) {
      put(step.path, ws.read(step.path), step.body);
    }
  }
  return NoteMigration(writes: writes, conflicts: const []);
}
