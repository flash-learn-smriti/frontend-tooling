import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart' show markdownSection;
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _bullet = RegExp(r'^\s*[-*]\s');

List<String> agentsMdIssues(Workspace ws, Step step) {
  if (step.packages.length != 1) {
    return const <String>[];
  }
  final String? dir = ws.packageDir(step.packages.single);
  if (dir == null || step.files.contains('$dir/AGENTS.md')) {
    return const <String>[];
  }
  if (!_changesRule(step)) {
    return const <String>[];
  }
  return <String>[
    '${step.path}: changes an AGENTS.md rule: list $dir/AGENTS.md in files:',
  ];
}

bool _changesRule(Step step) => (markdownSection(step.body, 'Do') ?? '')
    .split('\n')
    .any((String line) => _bullet.hasMatch(line) && line.contains('AGENTS.md'));
