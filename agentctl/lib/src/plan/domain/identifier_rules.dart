import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_notes.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

final RegExp _fencedBlock = RegExp(
  r'^\s*```.*?^\s*```[^\n]*$',
  multiLine: true,
  dotAll: true,
);
final RegExp _backticked = RegExp(r'`([^`\n]+)`');
final RegExp _identifier = RegExp(r'^[A-Z][a-z0-9]+(?:[A-Z][a-z0-9]*)+$');

List<String> identifierIssues(Workspace ws, Plan plan) {
  final String notesDir = '${plan.dir}/notes';
  if (!ws.exists(notesDir)) {
    return const <String>[];
  }
  final Map<String, String> bodies = specBodies(ws, plan);
  final Map<String, Set<String>> files = <String, Set<String>>{};
  bodies.forEach((String path, String body) {
    for (final RegExpMatch m in _backticked.allMatches(
      body.replaceAll(_fencedBlock, ''),
    )) {
      if (_identifier.hasMatch(m[1]!)) {
        files.putIfAbsent(m[1]!, () => <String>{}).add(path);
      }
    }
  });
  final List<String> out = <String>[];
  for (final MapEntry<String, Set<String>>(
        key: String id,
        value: Set<String> paths,
      )
      in files.entries) {
    if (paths.length < 3) {
      continue;
    }
    final String snake = snakeCase(id);
    final bool linked = paths.any(
      (String path) =>
          bodies[path]!.contains('[[specs/${plan.topic}/notes/$snake'),
    );
    if (ws.exists('$notesDir/$snake.md') && linked) {
      continue;
    }
    out.add(
      '${plan.dir}: `$id` appears in ${paths.length} files '
      '(${paths.join(', ')}) but no note '
      'specs/${plan.topic}/notes/$snake is linked',
    );
  }
  return out;
}

String snakeCase(String identifier) => identifier
    .replaceAll(RegExp('(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])'), '_')
    .toLowerCase();
