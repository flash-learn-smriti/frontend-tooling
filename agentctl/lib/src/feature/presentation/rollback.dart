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
  final String chain = stepId.split('-').first;
  final String branch = chainBranch(topic, chain);
  final String feat = featureBranch(topic);
  final Repo repo = repoFor(ws);
  await repo.fetch();
  final PullRequest? pr = await gh.findPr(head: branch).orThrow();

  Future<List<TrailerCommit>> stepCommits(String ref) async => <TrailerCommit>[
    for (final TrailerCommit c in parseLog(
      await repo.gitRepository.out(<String>[
        'log',
        '--reverse',
        '--format=%H%x1f%s%x1f%B%x1e',
        'origin/$feat..$ref',
      ]).orThrow(),
    ))
      if (c.topic == topic && c.chain == chain) c,
  ];

  if (pr == null || !pr.merged) {
    if (await repo.gitRepository.branch().orThrow() != branch) {
      throw GateError('check out $branch in the feature worktree first');
    }
    if ((await repo.pending()).isNotEmpty) {
      throw GateError('the tree is not clean');
    }
    final List<String> higher = <String>[
      for (final String ref in (await repo.gitRepository.out(<String>[
        'for-each-ref',
        '--format=%(refname:short)',
        'refs/heads/$feat--*',
        'refs/remotes/origin/$feat--*',
      ]).orThrow()).split('\n'))
        if (ref.isNotEmpty &&
            int.parse(ref.split('--').last) > int.parse(chain))
          ref,
    ];
    if (higher.isNotEmpty) {
      throw GateError(
        'cannot roll back $branch while ${higher.first} exists — '
        'a reset would strand the chains stacked on it',
      );
    }
    final List<TrailerCommit> all = await stepCommits('HEAD');
    final int first = all.indexWhere((TrailerCommit c) => c.step == stepId);
    if (first < 0) {
      throw GateError('no commits for step $stepId on $branch');
    }
    final List<TrailerCommit> dropped = all.sublist(first);
    say('Rolling $branch back to before $stepId. Discards:');
    for (final TrailerCommit c in dropped) {
      say('  $c');
    }
    if (!yes) {
      return GateResult(
        'rollback',
        ok: false,
        summary: 're-run with YES=1 to do it',
      );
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

  final List<TrailerCommit> commits = <TrailerCommit>[
    for (final TrailerCommit c in await stepCommits('origin/$branch'))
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
    return GateResult(
      'rollback',
      ok: false,
      summary: 're-run with YES=1 to do it',
    );
  }
  if ((await repo.pending()).isNotEmpty) {
    throw GateError('the tree is not clean');
  }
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
    await repo.gitRepository.run(<String>['revert', '--abort']).orThrow();
    await repo.gitRepository.out(<String>['switch', back]).orThrow();
    await repo.gitRepository.run(<String>['branch', '-D', revert]).orThrow();
    throw GateError(
      'the revert conflicts; revert by hand:\n${tail(r.output, 20)}',
    );
  }
  await repo.push(revert);
  final PullRequest revertPr = await gh
      .createPr(
        head: revert,
        base: feat,
        title: 'Revert step $stepId of $topic',
        body:
            'Reverts step `$stepId` (chain $chain, merged in ${pr.url}), built '
            'from the kept branch `$branch`.\n\n${commits.map((TrailerCommit c) => '- $c').join('\n')}',
        draft: false,
      )
      .orThrow();
  await repo.gitRepository.out(<String>['switch', back]).orThrow();
  return GateResult('rollback', ok: true, summary: 'revert PR ${revertPr.url}');
}
