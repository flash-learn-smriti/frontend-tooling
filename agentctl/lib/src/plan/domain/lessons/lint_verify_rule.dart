import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';

final RegExp _importOrMove = RegExp(
  r'\b(imports?|move[sd]?|renames?|renamed)\b',
  caseSensitive: false,
);

List<String> lintVerifyIssues(Step step) {
  final String doSection = markdownSection(step.body, 'Do') ?? '';
  final bool changesImports = doSection
      .split('\n')
      .any(
        (String line) => line.startsWith('- ') && _importOrMove.hasMatch(line),
      );
  if (!changesImports && step.fields['moves'] == null) {
    return const <String>[];
  }
  final String? lintRecipe = HostProfile.current.commands.lint?.toString();
  final bool lints = step.verify.any(
    (String v) =>
        (lintRecipe != null && v.contains(lintRecipe)) ||
        v.contains('dart analyze') ||
        v.contains('flutter analyze'),
  );
  if (lints) {
    return const <String>[];
  }
  return <String>[
    "${step.path}: adds imports or moves files: add ${HostProfile.current.commands.lint ?? 'the lint recipe'} or the package's analyze to verify:",
  ];
}
