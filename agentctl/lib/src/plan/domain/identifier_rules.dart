import '../../spec.dart';
import '../../workspace.dart';

final _fencedBlock = RegExp(
  r'^\s*```.*?^\s*```[^\n]*$',
  multiLine: true,
  dotAll: true,
);
final _backticked = RegExp(r'`([^`\n]+)`');
final _identifier = RegExp(r'^[A-Z][a-z0-9]+(?:[A-Z][a-z0-9]*)+$');
final _leadingFrontmatter = RegExp(r'^---\r?\n.*?\r?\n---\r?\n?', dotAll: true);

/// A backticked identifier repeated across the spec's bodies needs a note,
/// linked from at least one of them. Specs without a `notes/` folder predate
/// the rule and are exempt.
List<String> identifierIssues(Workspace ws, Plan plan) {
  final notesDir = '${plan.dir}/notes';
  if (!ws.exists(notesDir)) return const [];
  final bodies = <String, String>{
    if (ws.exists(plan.requirements))
      plan.requirements: ws
          .read(plan.requirements)
          .replaceFirst(_leadingFrontmatter, ''),
    if (ws.exists('${plan.dir}/plan.md'))
      '${plan.dir}/plan.md': ws
          .read('${plan.dir}/plan.md')
          .replaceFirst(_leadingFrontmatter, ''),
    for (final chain in plan.chains)
      for (final step in chain.steps) step.path: step.body,
  };
  final files = <String, Set<String>>{};
  bodies.forEach((path, body) {
    for (final m in _backticked.allMatches(body.replaceAll(_fencedBlock, ''))) {
      if (_identifier.hasMatch(m[1]!)) {
        files.putIfAbsent(m[1]!, () => {}).add(path);
      }
    }
  });
  final out = <String>[];
  for (final MapEntry(key: id, value: paths) in files.entries) {
    if (paths.length < 3) continue;
    final snake = snakeCase(id);
    final linked = paths.any(
      (path) => bodies[path]!.contains('[[specs/${plan.topic}/notes/$snake'),
    );
    if (ws.exists('$notesDir/$snake.md') && linked) continue;
    out.add(
      '${plan.dir}: `$id` appears in ${paths.length} files '
      '(${paths.join(', ')}) but no note '
      'specs/${plan.topic}/notes/$snake is linked',
    );
  }
  return out;
}

/// `DeckOptionsModel` → `deck_options_model`, `GitHub` → `git_hub`.
String snakeCase(String identifier) => identifier
    .replaceAll(RegExp(r'(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])'), '_')
    .toLowerCase();
