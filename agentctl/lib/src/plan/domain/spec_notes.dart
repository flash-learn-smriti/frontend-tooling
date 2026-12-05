import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

final RegExp _frontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

List<LinkedNote> specNotes(Workspace ws, Plan plan) {
  final String dir = '${plan.dir}/notes';
  if (!ws.exists(dir)) {
    return const <LinkedNote>[];
  }
  final List<String> names = <String>[
    for (final FileEntry e in ws.files.list(ws.abs(dir)).orThrow())
      if (e.type == EntryType.file && p.basename(e.path).endsWith('.md'))
        p.basename(e.path),
  ]..sort();
  return <LinkedNote>[
    for (final String name in names)
      LinkedNote.parse('$dir/$name', ws.read('$dir/$name')),
  ];
}

Map<String, String> specBodies(Workspace ws, Plan plan) => <String, String>{
  for (final String path in <String>[plan.requirements, '${plan.dir}/plan.md'])
    if (ws.exists(path))
      path: ws.read(path).replaceFirst(_frontmatter, '').trim(),
  for (final Chain chain in plan.chains)
    for (final Step step in chain.steps) step.path: step.body,
};
