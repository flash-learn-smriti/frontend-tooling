import '../../chain/domain/state_paths.dart';
import '../../core/result.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/format4_rules.dart';
import '../domain/note_migration.dart';
import '../domain/spec.dart';

/// Migrates one finished spec to notes, then judges it by the note rules.
Future<GateResult> migrateNotes(
  Workspace ws,
  String topic, {
  required GitHubRepositoryInterface gh,
  required bool force,
  required Future<List<String>> Function() planIssues,
}) async {
  final dir = Plan.dirOf(topic);
  for (final file in ['plan.md', 'requirements.md']) {
    if (!ws.exists('$dir/$file')) {
      throw GateError('$dir is not a spec: no $file');
    }
  }
  if (!force) {
    final branch = featureBranch(topic);
    final unmerged =
        '$branch is not merged into dev; '
        'pass --force to migrate anyway';
    final found = await gh.findPr(head: branch, base: 'dev');
    final pr = found.match(
      (f) => throw GateError('$unmerged\n${f.message}'),
      (pr) => pr,
    );
    if (pr == null || !pr.merged) throw GateError(unmerged);
  }

  final migration = noteMigration(ws, Plan.load(ws, topic));
  if (migration.conflicts.isNotEmpty) {
    throw GateError(migration.conflicts.join('\n'));
  }
  final changed = migration.writes.keys.toList()..sort();
  for (final path in changed) {
    ws.write(path, migration.writes[path]!);
  }

  final issues = format4Issues(ws, Plan.load(ws, topic));
  final other = (await planIssues()).where((i) => !issues.contains(i));
  final ok = issues.isEmpty;
  final base = changed.isEmpty
      ? 'nothing to migrate'
      : '${changed.length} file(s) changed';
  return GateResult(
    'migrate-notes',
    ok: ok,
    summary: ok ? base : '$base, ${issues.length} note issue(s)',
    data: {'changed': changed, 'issues': issues, 'other_issues': other.length},
  );
}
