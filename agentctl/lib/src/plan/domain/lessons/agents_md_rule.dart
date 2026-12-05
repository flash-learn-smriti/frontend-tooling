import 'package:agentctl/src/plan/domain/entities/package_deps.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart' show markdownSection;
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _exportBullet = RegExp(r'^- Export\b', caseSensitive: false);

List<String> agentsMdIssues(Workspace ws, Step step) {
  if (step.packages.length != 1) {
    return const <String>[];
  }
  final String? dir = ws.packageDir(step.packages.single);
  if (dir == null || step.files.contains('$dir/AGENTS.md')) {
    return const <String>[];
  }
  final String? reason = _reason(step);
  if (reason == null) {
    return const <String>[];
  }
  return <String>['${step.path}: $reason: list $dir/AGENTS.md in files:'];
}

String? _reason(Step step) {
  if (step.deps.values.any((PackageDeps d) => d.add.isNotEmpty)) {
    return 'adds a dependency';
  }
  final Object? exports = step.fields['exports'];
  final bool exported =
      (exports is List && exports.isNotEmpty) ||
      (markdownSection(step.body, 'Do') ?? '')
          .split('\n')
          .any(_exportBullet.hasMatch);
  return exported ? 'adds a barrel export' : null;
}
