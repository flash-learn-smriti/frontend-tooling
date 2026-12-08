import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

typedef ReferencingTests = List<String> Function(
  String packageDir,
  String symbol,
);

final RegExp _deletedSymbol = RegExp(
  r'^- (?:Delete|Remove|Drop|Rename)\b.*?`([A-Za-z_]\w*)`',
);

String _stillReferenced(String path, String symbol, String file) =>
    '$path: `$symbol` is deleted but $file still references it; list the '
    'file in tests: or in removes: files:';

List<String> existingTestIssues(
  Workspace ws,
  Step step, {
  required ReferencingTests referencing,
}) {
  if (step.packages.length != 1) {
    return const <String>[];
  }
  final String? dir = ws.packageDir(step.packages.single);
  if (dir == null) {
    return const <String>[];
  }
  final Set<String> listed = <String>{
    for (final TestSpec spec in step.tests) spec.file,
    ...step.removesFiles,
  };
  final String section = markdownSection(step.body, 'Do') ?? '';
  return <String>[
    for (final String line in section.split('\n'))
      if (_deletedSymbol.firstMatch(line) case final RegExpMatch m)
        for (final String file in referencing(dir, m[1]!))
          if (!listed.contains(file)) _stillReferenced(step.path, m[1]!, file),
  ];
}
