import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

final _frontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

/// Every `*.md` directly under the spec's `notes/`, in path order.
List<LinkedNote> specNotes(Workspace ws, Plan plan) {
  final dir = '${plan.dir}/notes';
  if (!ws.exists(dir)) return const [];
  final names = [
    for (final e in ws.files.list(ws.abs(dir)).orThrow())
      if (e.type == EntryType.file && p.basename(e.path).endsWith('.md'))
        p.basename(e.path),
  ]..sort();
  return [
    for (final name in names)
      LinkedNote.parse('$dir/$name', ws.read('$dir/$name')),
  ];
}

/// The spec's prose by path: requirements.md and plan.md without their
/// frontmatter, and each step's body.
Map<String, String> specBodies(Workspace ws, Plan plan) => {
  for (final path in [plan.requirements, '${plan.dir}/plan.md'])
    if (ws.exists(path))
      path: ws.read(path).replaceFirst(_frontmatter, '').trim(),
  for (final chain in plan.chains)
    for (final step in chain.steps) step.path: step.body,
};
