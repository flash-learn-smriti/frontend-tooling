import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

import 'plan_builders.dart';
import 'recording_shell.dart';

/// A spec note file of [kind] and [id] holding [body].
String noteText(String kind, String id, String body) =>
    '---\ntopic: topic\nkind: $kind\nid: $id\ntags: [spec-note]\n---\n$body\n';

String _defaultBody(String id) => '$id body text.';

/// An in-memory workspace holding the notes D2, D3 and A3 (plus A5 when
/// [withA5]) under `docs/specs/topic/notes/`, each body from [bodyOf].
Workspace notesWorkspace({
  String Function(String id) bodyOf = _defaultBody,
  bool withA5 = false,
}) {
  final ws = Workspace('/w', RecordingShell(), files: MemoryFileStore());
  void note(String name, String kind, String id) => ws.write(
    'docs/specs/topic/notes/$name.md',
    noteText(kind, id, bodyOf(id)),
  );
  note('d2_rollout', 'decision', 'D2');
  note('d3_x', 'decision', 'D3');
  note('a3_x', 'behaviour', 'A3');
  if (withA5) note('a5_z', 'behaviour', 'A5');
  return ws;
}

/// The implementer's brief for [step], the only step of a [format] plan.
StepBrief briefOf(Workspace ws, Step step, {required int format}) =>
    stepContext(
      ws,
      planOf([
        [step],
      ], format: format),
      step,
      role('implementer'),
      budgets: const Budgets(),
    );
