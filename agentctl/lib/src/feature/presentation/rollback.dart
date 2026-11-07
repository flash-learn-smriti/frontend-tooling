import '../../chain/domain/ledger.dart';
import '../../chain/domain/state_paths.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/trailers.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/local_env.dart';

/// Undoes step [stepId] and everything after it. Before the chain PR merges:
/// reset the chain branch and force-push it (with lease). After: open a PR
/// into `feat-<topic>` reverting the step's commits from the kept branch.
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
  final chain = stepId.split('-').first;
  final branch = chainBranch(topic, chain);
  final feat = featureBranch(topic);
  final repo = repoFor(ws);
  await repo.fetch();
  final pr = await gh.findPr(head: branch).orThrow();

  Future<List<TrailerCommit>> stepCommits(String ref) async => [
    for (final c in parseLog(
      await repo.gitRepository.out([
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
    final higher = [
      for (final ref in (await repo.gitRepository.out([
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
    final all = await stepCommits('HEAD');
    final first = all.indexWhere((c) => c.step == stepId);
    if (first < 0) throw GateError('no commits for step $stepId on $branch');
    final dropped = all.sublist(first);
    say('Rolling $branch back to before $stepId. Discards:');
    for (final c in dropped) {
      say('  $c');
    }
    if (!yes) {
      return GateResult(
        'rollback',
        ok: false,
        summary: 're-run with YES=1 to do it',
      );
    }
    await repo.gitRepository.out([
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

  final commits = [
    for (final c in await stepCommits('origin/$branch'))
      if (c.step == stepId) c,
  ];
  if (commits.isEmpty) {
    throw GateError('no commits for step $stepId on origin/$branch');
  }
  final revert = 'revert-$topic-$stepId';
  say(
    'Reverting ${commits.length} commit(s) of $stepId on a new branch $revert:',
  );
  for (final c in commits) {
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
  final back = await repo.gitRepository.branch().orThrow();
  await repo.gitRepository.out([
    'switch',
    '-c',
    revert,
    'origin/$feat',
  ]).orThrow();
  final r = await repo.gitRepository.run([
    'revert',
    '--no-edit',
    ...commits.reversed.map((c) => c.sha),
  ]).orThrow();
  if (!r.ok) {
    await repo.gitRepository.run(['revert', '--abort']).orThrow();
    await repo.gitRepository.out(['switch', back]).orThrow();
    await repo.gitRepository.run(['branch', '-D', revert]).orThrow();
    throw GateError(
      'the revert conflicts; revert by hand:\n${tail(r.output, 20)}',
    );
  }
  await repo.push(revert);
  final revertPr = await gh
      .createPr(
        head: revert,
        base: feat,
        title: 'Revert step $stepId of $topic',
        body:
            'Reverts step `$stepId` (chain $chain, merged in ${pr.url}), built '
            'from the kept branch `$branch`.\n\n${commits.map((c) => '- $c').join('\n')}',
        draft: false,
      )
      .orThrow();
  await repo.gitRepository.out(['switch', back]).orThrow();
  return GateResult('rollback', ok: true, summary: 'revert PR ${revertPr.url}');
}
