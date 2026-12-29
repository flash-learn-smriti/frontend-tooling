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

// quality-ignore: computational-isolation — _putSteps reads each file right before out.put, which only fills an in-memory map despite its name.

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
  final List<MigratedNote> examples = _migrated(
    plan.topic,
    oldExamples(requirements),
  );
  final List<MigratedNote> decisions = _migrated(
    plan.topic,
    oldDecisions(planText),
  );
  final List<MigratedNote> all = <MigratedNote>[...examples, ...decisions];

  final List<LinkedNote> existing = specNotes(ws, plan);
  final Map<String, String> conflicts = _noteConflicts(ws, plan, all, existing);
  if (conflicts.isNotEmpty) {
    return _conflictedMigration(conflicts);
  }

  final Map<String, String> writes = _newNoteWrites(ws, plan, all);
  final List<LinkedNote> linked = <LinkedNote>[
    ...existing,
    for (final MigratedNote n in all)
      LinkedNote.parse(_notePath(plan, n), n.content),
  ];
  final _NoteWriter out = _NoteWriter(ws, plan.topic, linked, writes);

  final String newRequirements = migratedRequirements(
    requirements,
    plan.topic,
    examples,
  );
  out.put(
    plan.requirements,
    newRequirements,
    newRequirements.replaceFirst(_frontmatter, ''),
  );
  final String newPlan = migratedPlan(planText, plan.topic, decisions);
  out.put(planPath, newPlan, newPlan.replaceFirst(_frontmatter, ''));
  _putSteps(ws, plan, out);
  return NoteMigration(writes: writes, conflicts: const <String>[]);
}

NoteMigration _conflictedMigration(Map<String, String> conflicts) {
  final List<String> keys = conflicts.keys.toList()..sort();
  return NoteMigration(
    writes: const <String, String>{},
    conflicts: <String>[for (final String k in keys) conflicts[k]!],
  );
}

void _putSteps(Workspace ws, Plan plan, _NoteWriter out) {
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      out.put(step.path, ws.read(step.path), step.body);
    }
  }
}

List<MigratedNote> _migrated(String topic, Iterable<OldEntry> entries) =>
    <MigratedNote>[for (final OldEntry e in entries) migratedNote(topic, e)];

String _notePath(Plan plan, MigratedNote n) => '${plan.dir}/notes/${n.name}.md';

Map<String, String> _noteConflicts(
  Workspace ws,
  Plan plan,
  List<MigratedNote> all,
  List<LinkedNote> existing,
) => <String, String>{
  ..._declaredConflicts(plan, all, existing),
  ..._contentConflicts(ws, plan, all),
};

Map<String, String> _declaredConflicts(
  Plan plan,
  List<MigratedNote> all,
  List<LinkedNote> existing,
) {
  final Map<String, String> conflicts = <String, String>{};
  final Map<String, String> ids = <String, String>{
    for (final MigratedNote n in all) n.entry.id: _notePath(plan, n),
  };
  for (final LinkedNote note in existing) {
    final String? target = ids[note.id];
    if (target != null && target != note.path) {
      conflicts[note.path] = '${note.path}: already declares ${note.id}';
    }
  }
  return conflicts;
}

Map<String, String> _contentConflicts(
  Workspace ws,
  Plan plan,
  List<MigratedNote> all,
) {
  final Map<String, String> conflicts = <String, String>{};
  for (final MigratedNote n in all) {
    final String path = _notePath(plan, n);
    if (ws.exists(path) && ws.read(path) != n.content) {
      conflicts[path] = '$path: exists with other content';
    }
  }
  return conflicts;
}

Map<String, String> _newNoteWrites(
  Workspace ws,
  Plan plan,
  List<MigratedNote> all,
) {
  final Map<String, String> writes = <String, String>{};
  for (final MigratedNote n in all) {
    final String path = _notePath(plan, n);
    if (!ws.exists(path)) {
      writes[path] = n.content;
    }
  }
  return writes;
}

class _NoteWriter {
  _NoteWriter(this._ws, this._topic, this._linked, this._writes);

  final Workspace _ws;
  final String _topic;
  final List<LinkedNote> _linked;
  final Map<String, String> _writes;

  void put(String path, String text, String body) {
    final String prefix = text.substring(0, text.length - body.length);
    final String linkedText = prefix + linkCopiedLines(body, _topic, _linked);
    if (!_ws.exists(path) || _ws.read(path) != linkedText) {
      _writes[path] = linkedText;
    }
  }
}
