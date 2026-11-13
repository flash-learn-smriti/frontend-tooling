import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

import '../../chain/domain/chain_titles.dart'
    show chainIssueTitle, featureIssueNumber;
import '../../chain/domain/state_paths.dart';
import '../../core/failure_bridge.dart';
import '../../github/domain/entities/board_config.dart';
import '../../github/domain/repositories/board_repository_interface.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../plan/domain/spec.dart';
import '../../reporting/domain/run_notes.dart' show runsDir;
import '../../workspace/domain/workspace.dart';
import '../domain/local_env.dart';
import '../domain/tracking.dart';

/// After `feat-<topic>` merged into dev: close the issues, delete the chain
/// and feature branches, and remove the worktree.
Future<GateResult> featureFinish(
  Workspace ws,
  String topic,
  GitHubRepositoryInterface gh,
  Say say, {
  required bool yes,
  required RepoFor repoFor,
  BoardRepositoryInterface? board,
  required StatePaths state,
}) async {
  if (p.basename(ws.root).contains('-wk-')) {
    throw GateError('run feature-finish from the main checkout');
  }
  final feat = featureBranch(topic);
  final pr = await gh.findPr(head: feat, base: 'dev').orThrow();
  if (pr == null || !pr.merged) {
    throw GateError(
      '$feat is not merged into dev yet${pr == null ? '' : ' (${pr.url})'}',
    );
  }
  final wt = worktreePathFor(ws.root, topic);
  final wtWs = Workspace(wt, ws.shell, files: ws.files);
  final plan = ws.files.exists(wt) ? Plan.load(wtWs, topic) : null;
  final chains = plan?.chains.map((c) => c.tag).toList() ?? <String>[];
  final branches = [for (final c in chains) chainBranch(topic, c), feat];
  say('Finishing $topic (${pr.url}):');
  say('  close the chain issues and the feature issue');
  say('  delete branches: ${branches.join(', ')} (local and origin)');
  say('  remove the worktree $wt');
  if (!yes) {
    return GateResult(
      'feature-finish',
      ok: false,
      summary: 're-run with YES=1 to do it',
    );
  }

  if (ws.files.exists(wt) &&
      (await repoFor(
        wtWs,
      ).pending()).any((c) => !c.path.startsWith('$specsRoot/'))) {
    throw GateError(
      '$wt has uncommitted changes; commit or discard them first',
    );
  }
  final git = repoFor(ws).gitRepository;
  await board?.ensureReady().orThrow();
  for (final c in chains) {
    final issue = await gh.findIssue(chainIssueTitle(topic, c, '')).orThrow();
    if (issue != null && issue.open) {
      await gh
          .closeIssue(issue.number, comment: 'Shipped in ${pr.url}.')
          .orThrow();
    }
    if (issue != null) await setCard(board, issue.number, BoardStatus.done);
  }
  if (plan != null) {
    final feature = featureIssueNumber(wtWs.read(plan.requirements));
    if (feature != null) {
      final issue = await gh.issue(feature).orThrow();
      if (issue.open) {
        await gh
            .closeIssue(feature, comment: 'Shipped in ${pr.url}.')
            .orThrow();
      }
      await board?.setStatus(feature, BoardStatus.done).orThrow();
      if (await closeMilestoneIfDone(gh, issue.milestone)) {
        say('✔ closed milestone "${issue.milestone}": every issue in it is');
      }
    }
  }
  if (ws.files.exists(wt)) {
    await git.run(['worktree', 'remove', '--force', wt]).orThrow();
  }
  for (final b in branches) {
    await git.run(['branch', '-D', b]).orThrow();
    await git.run(['push', 'origin', '--delete', b]).orThrow();
  }
  final saved = saveRunRecords(state, files: ws.files, [
    ws.abs(Plan.dirOf(topic)),
    wtWs.abs(Plan.dirOf(topic)),
  ], into: ws.abs(runsDir(Plan.dirOf(topic))));
  if (saved.isNotEmpty) {
    say(
      'Saved the run records of chains that never wrapped up, uncommitted, '
      'in ${runsDir(Plan.dirOf(topic))}: ${saved.join(', ')}. Commit them on '
      'the branch you keep docs on.',
    );
  }
  if (ws.files.exists(state.trustedDir)) {
    await git.run([
      'worktree',
      'remove',
      '--force',
      state.trustedDir,
    ]).orThrow();
  }
  ws.files.delete(state.dir, recursive: true).orThrow();
  await git.run(['worktree', 'prune']).orThrow();
  return GateResult('feature-finish', ok: true, summary: '$topic finished');
}

/// Copies what [state] holds of chains the committed notes lack into [into]
/// (a `runs/` folder): the run note a halt wrote and each chain's ledger, which
/// the state dir takes with it when it goes. A chain whose note or ledger is
/// already under `runs/` of one of [planDirs] keeps the committed copy.
/// Returns the files written, relative to [into].
List<String> saveRunRecords(
  StatePaths state,
  List<String> planDirs, {
  required FileStore files,
  required String into,
}) {
  bool committed(String rel) =>
      planDirs.any((d) => files.exists(p.join(runsDir(d), rel)));
  final saved = <String>[];
  void copy(String from, String rel) {
    if (!files.exists(from) || committed(rel)) return;
    files.write(p.join(into, rel), files.read(from).orThrow()).orThrow();
    saved.add(rel);
  }

  if (!files.exists(state.dir)) return saved;
  final chains = [
    for (final e in files.list(state.dir).orThrow())
      if (e.type == EntryType.file)
        if (RegExp(r'^chain-(\d+)\.jsonl$').firstMatch(p.basename(e.path))
            case final m?)
          m[1]!,
  ]..sort();
  for (final c in chains) {
    copy(state.runNote(c), 'chain-$c.md');
    copy(state.ledger(c), 'assets/chain-$c.jsonl');
  }
  return saved;
}
