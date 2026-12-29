import 'dart:convert';

import 'package:agentctl/src/chain/domain/chain_titles.dart'
    show chainIssueTitle, featureIssueNumber;
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/reporting/domain/gate_failures.dart';
import 'package:agentctl/src/reporting/domain/run_notes.dart'
    show gateFailuresPath, runsDir;
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

// quality-ignore: parameter-count — featureFinish takes the GitHub port, board, repo factory and state paths as separate injected inputs, each used once in the gate

Future<GateResult> featureFinish(
  Workspace ws,
  String topic,
  GitHubRepositoryInterface gh,
  Say say, {
  required bool yes,
  required RepoFor repoFor,
  required StatePaths state,
  BoardRepositoryInterface? board,
}) async {
  if (p.basename(ws.root).contains('-wk-')) {
    throw GateError('run feature-finish from the main checkout');
  }
  final String feat = featureBranch(topic);
  final PullRequest pr = await _mergedPr(gh, feat);
  final String wt = worktreePathFor(ws.root, topic);
  final Workspace wtWs = Workspace(wt, ws.shell, files: ws.files);
  final Plan? plan = _worktreePlan(ws, wt, wtWs, topic);
  final List<String> chains = _chainTags(plan);
  final List<String> branches = _branchesToDelete(topic, chains, feat);
  _announce(say, topic, pr.url, wt, branches);
  if (!yes) {
    return GateResult(
      'feature-finish',
      ok: false,
      summary: 're-run with YES=1 to do it',
    );
  }

  await _requireNoUncommittedWork(ws, wt, wtWs, repoFor);
  final GitRepositoryInterface git = repoFor(ws).gitRepository;
  await board?.ensureReady().orThrow();
  await _closeChainIssues(gh, board, topic, chains, pr.url);
  if (plan != null) {
    await _closeFeatureIssue(
      gh,
      board,
      wtWs.read(plan.requirements),
      pr.url,
      say,
    );
  }
  await _removeWorktreeAndBranches(git, ws, wt, branches);
  final List<String> saved = saveRunRecords(state, files: ws.files, <String>[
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
  _saveGateFailures(ws, topic, say);
  await _clearState(ws, state, git);
  return GateResult('feature-finish', ok: true, summary: '$topic finished');
}

Plan? _worktreePlan(Workspace ws, String wt, Workspace wtWs, String topic) =>
    ws.files.exists(wt) ? Plan.load(wtWs, topic) : null;

List<String> _chainTags(Plan? plan) =>
    plan?.chains.map((Chain c) => c.tag).toList() ?? <String>[];

List<String> _branchesToDelete(
  String topic,
  List<String> chains,
  String feat,
) => <String>[for (final String c in chains) chainBranch(topic, c), feat];

void _announce(
  Say say,
  String topic,
  String prUrl,
  String wt,
  List<String> branches,
) {
  say('Finishing $topic ($prUrl):');
  say('  close the chain issues and the feature issue');
  say('  delete branches: ${branches.join(', ')} (local and origin)');
  say('  remove the worktree $wt');
}

Future<PullRequest> _mergedPr(GitHubRepositoryInterface gh, String feat) async {
  final PullRequest? pr = await gh
      .findPr(head: feat, base: HostProfile.current.baseBranch)
      .orThrow();
  if (pr == null || !pr.merged) {
    throw GateError(
      '$feat is not merged into ${HostProfile.current.baseBranch} yet${pr == null ? '' : ' (${pr.url})'}',
    );
  }
  return pr;
}

Future<void> _requireNoUncommittedWork(
  Workspace ws,
  String wt,
  Workspace wtWs,
  RepoFor repoFor,
) async {
  if (ws.files.exists(wt) &&
      (await repoFor(
        wtWs,
      ).pending()).any((Change c) => !c.path.startsWith('$specsRoot/'))) {
    throw GateError(
      '$wt has uncommitted changes; commit or discard them first',
    );
  }
}

Future<void> _closeChainIssues(
  GitHubRepositoryInterface gh,
  BoardRepositoryInterface? board,
  String topic,
  List<String> chains,
  String prUrl,
) async {
  for (final String c in chains) {
    final Issue? issue = await gh
        .findIssue(chainIssueTitle(topic, c, ''))
        .orThrow();
    if (issue == null) {
      continue;
    }
    if (issue.open) {
      await gh
          .closeIssue(issue.number, comment: 'Shipped in $prUrl.')
          .orThrow();
    }
    await setCard(board, issue.number, BoardStatus.done);
  }
}

Future<void> _closeFeatureIssue(
  GitHubRepositoryInterface gh,
  BoardRepositoryInterface? board,
  String requirements,
  String prUrl,
  Say say,
) async {
  final int? feature = featureIssueNumber(requirements);
  if (feature == null) {
    return;
  }
  final Issue issue = await gh.issue(feature).orThrow();
  if (issue.open) {
    await gh.closeIssue(feature, comment: 'Shipped in $prUrl.').orThrow();
  }
  await board?.setStatus(feature, BoardStatus.done).orThrow();
  if (await closeMilestoneIfDone(gh, issue.milestone)) {
    say('✔ closed milestone "${issue.milestone}": every issue in it is');
  }
}

Future<void> _removeWorktreeAndBranches(
  GitRepositoryInterface git,
  Workspace ws,
  String wt,
  List<String> branches,
) async {
  if (ws.files.exists(wt)) {
    await git.run(<String>['worktree', 'remove', '--force', wt]).orThrow();
  }
  for (final String b in branches) {
    await git.run(<String>['branch', '-D', b]).orThrow();
    await git.run(<String>['push', 'origin', '--delete', b]).orThrow();
  }
}

Future<void> _clearState(
  Workspace ws,
  StatePaths state,
  GitRepositoryInterface git,
) async {
  if (ws.files.exists(state.trustedDir)) {
    await git.run(<String>[
      'worktree',
      'remove',
      '--force',
      state.trustedDir,
    ]).orThrow();
  }
  ws.files.delete(state.dir, recursive: true).orThrow();
  await git.run(<String>['worktree', 'prune']).orThrow();
}

List<String> saveRunRecords(
  StatePaths state,
  List<String> planDirs, {
  required FileStore files,
  required String into,
}) {
  bool committed(String rel) =>
      planDirs.any((String d) => files.exists(p.join(runsDir(d), rel)));
  final List<String> saved = <String>[];
  void copy(String from, String rel) {
    if (!files.exists(from) || committed(rel)) {
      return;
    }
    files.write(p.join(into, rel), files.read(from).orThrow()).orThrow();
    saved.add(rel);
  }

  if (!files.exists(state.dir)) {
    return saved;
  }
  final List<String> chains = <String>[
    for (final FileEntry e in files.list(state.dir).orThrow())
      if (e.type == EntryType.file)
        if (RegExp(r'^chain-(\d+)\.jsonl$').firstMatch(p.basename(e.path))
            case final RegExpMatch m?)
          m[1]!,
  ]..sort();
  for (final String c in chains) {
    copy(state.runNote(c), 'chain-$c.md');
    copy(state.ledger(c), 'assets/chain-$c.jsonl');
  }
  return saved;
}

void _saveGateFailures(Workspace ws, String topic, Say say) {
  final String dir = ws.abs(p.join('.agent', 'runs', topic));
  if (!ws.files.exists(dir)) {
    return;
  }
  final List<Map<String, Object?>> reports = <Map<String, Object?>>[];
  for (final FileEntry e in ws.files.list(dir).orThrow()) {
    if (e.type != EntryType.file || !e.path.endsWith('.json')) {
      continue;
    }
    try {
      final Object? json = jsonDecode(ws.files.read(e.path).orThrow());
      if (json is Map<String, Object?>) {
        reports.add(json);
      }
    } on FormatException {
      continue;
    }
  }
  final String? note = gateFailuresNote(topic, reports);
  if (note != null) {
    final String rel = gateFailuresPath(Plan.dirOf(topic));
    ws.files.write(ws.abs(rel), note).orThrow();
    say('Saved the gate failure summary, uncommitted, in $rel.');
  }
  ws.files.delete(dir, recursive: true).orThrow();
}
