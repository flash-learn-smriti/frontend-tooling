import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/entities/note_migration.dart';
import 'package:agentctl/src/plan/domain/format4_rules.dart';
import 'package:agentctl/src/plan/domain/note_migration.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';

Future<GateResult> migrateNotes(
  Workspace ws,
  String topic, {
  required GitHubRepositoryInterface gh,
  required bool force,
  required Future<List<String>> Function() planIssues,
}) async {
  final String dir = Plan.dirOf(topic);
  _requireSpecDir(ws, dir);
  if (!force) {
    await _requireMerged(gh, topic);
  }

  final NoteMigration migration = noteMigration(ws, Plan.load(ws, topic));
  if (migration.conflicts.isNotEmpty) {
    throw GateError(migration.conflicts.join('\n'));
  }
  final List<String> changed = _writeMigration(ws, migration);

  final List<String> issues = format4Issues(ws, Plan.load(ws, topic));
  final Iterable<String> other = (await planIssues()).where(
    (String i) => !issues.contains(i),
  );
  return _migrationResult(changed, issues, other.length);
}

void _requireSpecDir(Workspace ws, String dir) {
  for (final String file in <String>['plan.md', 'requirements.md']) {
    if (!ws.exists('$dir/$file')) {
      throw GateError('$dir is not a spec: no $file');
    }
  }
}

Future<void> _requireMerged(GitHubRepositoryInterface gh, String topic) async {
  final String branch = featureBranch(topic);
  final String unmerged =
      '$branch is not merged into ${HostProfile.current.baseBranch}; '
      'pass --force to migrate anyway';
  final Either<Failure, PullRequest?> found = await gh.findPr(
    head: branch,
    base: HostProfile.current.baseBranch,
  );
  final PullRequest? pr = found.match(
    (Failure f) => throw GateError('$unmerged\n${f.message}'),
    (PullRequest? pr) => pr,
  );
  if (pr == null || !pr.merged) {
    throw GateError(unmerged);
  }
}

GateResult _migrationResult(
  List<String> changed,
  List<String> issues,
  int other,
) {
  final bool ok = issues.isEmpty;
  final String base = changed.isEmpty
      ? 'nothing to migrate'
      : '${changed.length} file(s) changed';
  return GateResult(
    'migrate-notes',
    ok: ok,
    summary: ok ? base : '$base, ${issues.length} note issue(s)',
    data: <String, Object?>{
      'changed': changed,
      'issues': issues,
      'other_issues': other,
    },
  );
}

List<String> _writeMigration(Workspace ws, NoteMigration migration) {
  final List<String> changed = _sortedPaths(migration);
  for (final String path in changed) {
    ws.write(path, migration.writes[path]!);
  }
  return changed;
}

List<String> _sortedPaths(NoteMigration m) => m.writes.keys.toList()..sort();
