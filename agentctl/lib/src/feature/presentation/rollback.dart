import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

// quality-ignore: parameter-count — rollback is the command entry point and its repo factory, state paths and yes flag are separate injected inputs
// quality-ignore: dependency-fan-out — _Rollback runs the unmerged reset and the merged revert paths, which share the repo, GitHub port and state paths but use each one differently

Future<GateResult> rollback(
  Workspace ws,
  String topic,
  String stepId,
  GitHubRepositoryInterface gh,
  Say say, {
  required bool yes,
  required RepoFor repoFor,
  required StatePaths state,
}) async {
  final Repo repo = repoFor(ws);
  final _Rollback run = _Rollback(
    ws: ws,
    topic: topic,
    stepId: stepId,
    repo: repo,
    gh: gh,
    say: say,
    yes: yes,
    state: state,
  );
  await repo.fetch();
  final PullRequest? pr = await gh.findPr(head: run.branch).orThrow();
  if (pr == null || !pr.merged) {
    return run.unmerged();
  }
  return run.merged(pr);
}

final class _Rollback {
  _Rollback({
    required this.ws,
    required this.topic,
    required this.stepId,
    required this.repo,
    required this.gh,
    required this.say,
    required this.yes,
    required this.state,
  });

  final Workspace ws;
  final String topic;
  final String stepId;
  final Repo repo;
  final GitHubRepositoryInterface gh;
  final Say say;
  final bool yes;
  final StatePaths state;

  String get chain => stepId.split('-').first;
  String get branch => chainBranch(topic, chain);
  String get feat => featureBranch(topic);

  Future<GateResult> unmerged() async {
    await _checkUnmergedTree();
    final List<TrailerCommit> dropped = await _droppedCommits();
    say('Rolling $branch back to before $stepId. Discards:');
    for (final TrailerCommit c in dropped) {
      say('  $c');
    }
    if (!yes) {
      return _needsYes();
    }
    await repo.gitRepository.out(<String>[
      'reset',
      '--hard',
      '${dropped.first.sha}^',
    ]).orThrow();
    await repo.push(branch, force: true);
    InProgress.clear(state.inProgress, files: ws.files);
    return GateResult(
      'rollback',
      ok: true,
      summary:
          '$branch reset before $stepId (${dropped.length} commits); re-run just chain',
    );
  }

  Future<GateResult> merged(PullRequest pr) async {
    final List<TrailerCommit> commits = <TrailerCommit>[
      for (final TrailerCommit c in await _stepCommits('origin/$branch'))
        if (c.step == stepId) c,
    ];
    if (commits.isEmpty) {
      throw GateError('no commits for step $stepId on origin/$branch');
    }
    final String revert = 'revert-$topic-$stepId';
    say(
      'Reverting ${commits.length} commit(s) of $stepId on a new branch $revert:',
    );
    for (final TrailerCommit c in commits) {
      say('  $c');
    }
    if (!yes) {
      return _needsYes();
    }
    await _requireCleanTree();
    final String back = await repo.gitRepository.branch().orThrow();
    await repo.gitRepository.out(<String>[
      'switch',
      '-c',
      revert,
      'origin/$feat',
    ]).orThrow();
    final ProcResult r = await repo.gitRepository.run(<String>[
      'revert',
      '--no-edit',
      ...commits.reversed.map((TrailerCommit c) => c.sha),
    ]).orThrow();
    if (!r.ok) {
      await _abortConflict(back, revert, r);
    }
    await repo.push(revert);
    final PullRequest revertPr = await gh
        .createPr(
          head: revert,
          base: feat,
          title: 'Revert step $stepId of $topic',
          body: _revertBody(pr, commits),
          draft: false,
        )
        .orThrow();
    await repo.gitRepository.out(<String>['switch', back]).orThrow();
    return GateResult(
      'rollback',
      ok: true,
      summary: 'revert PR ${revertPr.url}',
    );
  }

  Future<List<TrailerCommit>> _stepCommits(String ref) async {
    final String log = await repo.gitRepository.out(<String>[
      'log',
      '--reverse',
      '--format=%H%x1f%s%x1f%B%x1e',
      'origin/$feat..$ref',
    ]).orThrow();
    return <TrailerCommit>[
      for (final TrailerCommit c in parseLog(log))
        if (c.topic == topic && c.chain == chain) c,
    ];
  }

  GateResult _needsYes() =>
      GateResult('rollback', ok: false, summary: 're-run with YES=1 to do it');

  Future<void> _requireCleanTree() async {
    if ((await repo.pending()).isNotEmpty) {
      throw GateError('the tree is not clean');
    }
  }

  Future<void> _checkUnmergedTree() async {
    if (await repo.gitRepository.branch().orThrow() != branch) {
      throw GateError('check out $branch in the feature worktree first');
    }
    await _requireCleanTree();
    final List<String> higher = await _higherChains();
    if (higher.isNotEmpty) {
      throw GateError(
        'cannot roll back $branch while ${higher.first} exists — '
        'a reset would strand the chains stacked on it',
      );
    }
  }

  Future<List<String>> _higherChains() async {
    final String refs = await repo.gitRepository.out(<String>[
      'for-each-ref',
      '--format=%(refname:short)',
      'refs/heads/$feat--*',
      'refs/remotes/origin/$feat--*',
    ]).orThrow();
    return <String>[
      for (final String ref in refs.split('\n'))
        if (ref.isNotEmpty &&
            int.parse(ref.split('--').last) > int.parse(chain))
          ref,
    ];
  }

  Future<List<TrailerCommit>> _droppedCommits() async {
    final List<TrailerCommit> all = await _stepCommits('HEAD');
    final int first = all.indexWhere((TrailerCommit c) => c.step == stepId);
    if (first < 0) {
      throw GateError('no commits for step $stepId on $branch');
    }
    return all.sublist(first);
  }

  Future<Never> _abortConflict(String back, String revert, ProcResult r) async {
    await repo.gitRepository.run(<String>['revert', '--abort']).orThrow();
    await repo.gitRepository.out(<String>['switch', back]).orThrow();
    await repo.gitRepository.run(<String>['branch', '-D', revert]).orThrow();
    throw GateError(
      'the revert conflicts; revert by hand:\n${tail(r.output, 20)}',
    );
  }

  String _revertBody(PullRequest pr, List<TrailerCommit> commits) =>
      'Reverts step `$stepId` (chain $chain, merged in ${pr.url}), built '
      'from the kept branch `$branch`.\n\n${commits.map((TrailerCommit c) => '- $c').join('\n')}';
}
