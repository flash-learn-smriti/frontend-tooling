import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

List<String> duplicateTestIssues(Workspace ws, Step step) {
  final String? dir = step.packages.length == 1
      ? ws.packageDir(step.packages.single)
      : null;
  if (dir == null) {
    return const <String>[];
  }
  final List<String> existing = <String>[
    for (final FileEntry e
        in ws.files
            .list(ws.abs(dir), recursive: true)
            .getOrElse((_) => <FileEntry>[]))
      if (e.type == EntryType.file && e.path.endsWith('_test.dart'))
        p.posix.relative(e.path, from: ws.root),
  ];
  return <String>[
    for (final TestSpec test in step.tests)
      if (!ws.exists(test.file))
        for (final String other in existing)
          if (p.posix.basename(other) == p.posix.basename(test.file) &&
              other != test.file &&
              !step.body.contains(other))
            _message(step, test.file, other),
  ];
}

String _message(Step step, String file, String other) =>
    '${step.path}: tests: $file duplicates the existing $other: '
    'extend that file, or name it in the step';
