/// The feature lifecycle around chain runs: start a worktree, publish the
/// plan to GitHub, roll a step back, check the env bake, finish the feature.
library;

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

import '../chain/domain/chain_titles.dart'
    show chainIssueTitle, featureIssueNumber, titleOfChain;
import '../commands/deps.dart' show markResolved;
import '../commands/plan_check.dart';
import '../commands/spec_docs.dart' show setFrontmatterValue;
import '../config.dart';
import '../core/failure_bridge.dart';
import '../milestone.dart' show daysFor;
import '../result.dart';
import '../shell.dart';
import '../spec.dart';
import '../workspace.dart';
import 'board.dart';
import 'briefs.dart';
import 'github.dart';
import 'ledger.dart';
import 'lifecycle.dart';
import 'native_assets.dart';
import 'paths.dart';
import 'pr_body.dart';
import 'repo.dart';
import 'run_notes.dart' show runsDir;
import 'templates.dart';
import 'tracking.dart';
import 'trailers.dart';

typedef Say = void Function(String line);

/// Builds the [Repo] of a workspace; [read] fetches templates (self hosting).
typedef RepoFor = Repo Function(
  Workspace ws, {
  String Function(String rel)? read,
});

const envDir = 'packages/core/env';
const tlsDir = 'apps/smriti/tls';
const envGenerated = 'packages/core/lib/src/config/env/env.g.dart';

// ------------------------------------------------------------- feature-start

/// Creates `<repo>-wk-<topic>` on `feat-<topic>` from `origin/dev`, moves the
/// spec in, gives it the main checkout's `.env.dev` and TLS certificate
/// ([copyLocalEnv]), resolves dependencies and runs codegen. [selfHosting]
/// writes `self_hosting: true` into the new requirements.md.
Future<GateResult> featureStart(
  Workspace ws,
  String topic,
  String? issue,
  String sdk,
  Say say, {
  required RepoFor repoFor,
  GitHub? gh,
  Board? board,
  bool force = false,
  bool selfHosting = false,
}) async {
  if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(topic)) {
    throw GateError('TOPIC must be snake_case, e.g. browse_page');
  }
  if (p.basename(ws.root).contains('-wk-')) {
    throw GateError('run feature-start from the main checkout, not a worktree');
  }
  final issueNumber = issue == null ? null : int.tryParse(issue);
  var forcedPast = <int>[];
  if (issueNumber != null && gh != null) {
    final refusal = await checkBlockers(gh, issueNumber, force: force);
    if (refusal != null) return refusal;
    if (force) {
      forcedPast = [
        for (final b in await openBlockers(gh, issueNumber)) b.number,
      ];
      if (forcedPast.isNotEmpty) {
        say('⚠ forced past ${forcedPast.map((n) => '#$n').join(', ')}');
      }
    }
    await board?.ensureReady().orThrow();
  }
  final repo = repoFor(ws);
  final wt = worktreePathFor(ws.root, topic);
  final branch = featureBranch(topic);
  await repo.fetch();

  if (!ws.files.exists(wt)) {
    final remote = await repo.remoteBranchExists(branch);
    final local = await repo.gitRepository.branchExists(branch).orThrow();
    await repo.gitRepository.out([
      'worktree',
      'add',
      if (!remote && !local) ...[
        '-b',
        branch,
        wt,
        'origin/dev',
      ] else ...[
        wt,
        branch,
      ],
    ]).orThrow();
    say('✔ worktree $wt on $branch');
  } else {
    say('• worktree $wt already exists');
  }
  final wtWs = Workspace(wt, ws.shell, files: ws.files);
  final wtRepo = repoFor(wtWs);

  final spec = Plan.dirOf(topic);
  if (!wtWs.exists('$spec/requirements.md')) {
    if (ws.exists('$spec/requirements.md')) {
      final moved = await moveSpec(ws, wtWs, spec, repoFor: repoFor);
      say(
        moved
            ? '✔ moved $spec in from ${ws.root}'
            : '✔ copied $spec from ${ws.root} (it is tracked there, so it stays)',
      );
    } else {
      final r = await ws.run('dart', [
        'run',
        'tool/agentctl/bin/agentctl.dart',
        'new-spec',
        topic,
        ?issue,
      ], cwd: wt);
      if (!r.ok) throw GateError('new-spec failed: ${r.output}');
      say('✔ created $spec/requirements.md — fill it in before /plan-feature');
    }
    if (issueNumber != null && gh != null) {
      final path = '$spec/requirements.md';
      wtWs.write(
        path,
        applyStartInfo(
          wtWs.read(path),
          await readStartInfo(gh, issueNumber, forcedPast: forcedPast),
        ),
      );
    }
    if (selfHosting) {
      final path = '$spec/requirements.md';
      wtWs.write(
        path,
        setFrontmatterValue(wtWs.read(path), 'self_hosting', 'true'),
      );
    }
    await wtRepo.commit(
      subject: 'docs($topic): requirements',
      trailers: {'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(allowed: (path) => path.startsWith('$spec/')),
    );
  }
  await wtRepo.push(branch);
  if (issueNumber != null) await startOnBoard(board, issueNumber);

  for (final line in copyLocalEnv(ws, wtWs)) {
    say('✔ $line');
  }
  final generated = await wtRepo.gitRepository.run([
    'ls-files',
    '--error-unmatch',
    envGenerated,
  ]).orThrow();
  if (generated.ok) {
    await wtRepo.gitRepository.out([
      'update-index',
      '--skip-worktree',
      envGenerated,
    ]).orThrow();
  }

  final env = {
    'PATH': '$sdk/bin:${Platform.environment['PATH']}',
    'ENV': 'dev',
  };
  for (final (cmd, args) in [
    ('flutter', ['pub', 'get']),
    ('just', ['codegen']),
  ]) {
    say('… $cmd ${args.join(' ')}');
    final r = await ws.shell.runWithEnv(cmd, args, cwd: wt, env: env);
    if (!r.ok) {
      throw GateError('$cmd ${args.join(' ')} failed:\n${tail(r.output, 30)}');
    }
  }
  markResolved(wtWs);
  await seedNativeAssets(wtWs);
  // Codegen emits unformatted code over the committed, formatted files.
  await ws.shell.runWithEnv('just', ['format'], cwd: wt, env: env);
  // Anything still different lagged its sources on dev: start from a tree
  // codegen agrees with, so no agent's commit carries the drift.
  if ((await wtRepo.pending()).isNotEmpty) {
    await wtRepo.commit(
      subject: 'chore($topic): regenerate code',
      body: 'Codegen output at feature start (ENV=dev).',
      trailers: {'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(
        allowed: (path) =>
            path.startsWith('packages/') ||
            path.startsWith('apps/') ||
            path == 'pubspec.lock',
      ),
    );
    await wtRepo.push(branch);
    say('✔ committed regenerated code that was stale on dev');
  }

  final mono = p.dirname(ws.root);
  final ignored = await repoFor(Workspace(mono, ws.shell)).gitRepository
      .run(['check-ignore', '-q', wt])
      .orThrow();
  if (!ignored.ok) {
    say(
      '⚠ ${p.basename(wt)} is not git-ignored in $mono — add "*-wk-*/" to its .gitignore',
    );
  }
  return GateResult(
    'feature-start',
    ok: true,
    summary: 'worktree ready: $wt',
    data: {
      'worktree': wt,
      'branch': branch,
      'next':
          'cd $wt && claude, then /plan-feature $topic, then just publish-plan TOPIC=$topic',
    },
  );
}

/// Copies [from]'s `.env.dev` and [tlsDir] into the worktree [to], replacing
/// what is there, so it bakes and serves what the developer's checkout does.
/// Without a `.env.dev` in [from] it falls back to [writeDummyEnv]. Returns
/// one line per thing written, for `say`.
List<String> copyLocalEnv(Workspace from, Workspace to) {
  const env = '$envDir/.env.dev';
  final done = <String>[];
  if (from.exists(env)) {
    to.write(env, from.read(env));
    done.add('$env from ${from.root}');
  } else if (writeDummyEnv(to)) {
    done.add('$env from .env.example (dummy values: ${from.root} has none)');
  }
  if (from.exists(tlsDir)) {
    _copyDir(from.files, from.abs(tlsDir), to.abs(tlsDir));
    done.add('$tlsDir from ${from.root}');
  }
  return done;
}

/// Writes [dummyEnv] to `.env.dev` unless it already exists (a real one is
/// never overwritten) or there is no `.env.example`. True when it wrote.
bool writeDummyEnv(Workspace ws) {
  const example = '$envDir/.env.example';
  const target = '$envDir/.env.dev';
  if (!ws.exists(example) || ws.exists(target)) return false;
  ws.write(
    target,
    dummyEnv(
      ws.read(example),
      ws.read('packages/core/lib/src/config/env/env.dart'),
    ),
  );
  return true;
}

/// A `.env.dev` with no real value in it, built from [example]: invalid
/// placeholders (`...`) are dropped so `env.dart`'s defaults apply, except
/// URLs, hosts and keys, which get obviously fake values.
String dummyEnv(String example, String envDart) {
  final types = {
    for (final m in RegExp(
      r"varName:\s*'(\w+)'[\s\S]*?static\s+const\s+(\w+)\s",
    ).allMatches(envDart))
      m[1]!: m[2]!,
  };
  final out = <String>[
    '# Generated by agentctl feature-start from .env.example: dummy values only.',
  ];
  for (final line in const LineSplitter().convert(example)) {
    final m = RegExp(r'^\s*([A-Z0-9_]+)\s*=\s*(.*)$').firstMatch(line);
    if (m == null) {
      out.add(line);
      continue;
    }
    final key = m[1]!;
    final value = m[2]!.trim();
    final type = types[key] ?? 'String';
    final valid = switch (type) {
      'bool' => value == 'true' || value == 'false',
      'int' => int.tryParse(value) != null,
      _ => value.isNotEmpty && value != '...',
    };
    if (valid) {
      out.add('$key=$value');
    } else if (type == 'String' && RegExp(r'(URL|HOST)$').hasMatch(key)) {
      out.add('$key=https://example.invalid');
    } else if (type == 'String' &&
        RegExp(r'(KEY|TOKEN|SECRET)$').hasMatch(key)) {
      out.add('$key=dummy');
    }
  }
  return '${out.join('\n')}\n';
}

/// Copies the spec at [dir] from the main checkout into the worktree, then
/// deletes the original unless git tracks it, so a draft can't be committed
/// to `dev` or drift from the worktree's copy. True when it was deleted.
Future<bool> moveSpec(
  Workspace from,
  Workspace to,
  String dir, {
  required RepoFor repoFor,
}) async {
  _copyDir(from.files, from.abs(dir), to.abs(dir));
  final tracked = await repoFor(from).gitRepository
      .run(['ls-files', '--', dir])
      .orThrow();
  if (tracked.stdout.trim().isNotEmpty) return false;
  from.files.delete(from.abs(dir), recursive: true).orThrow();
  return true;
}

void _copyDir(FileStore files, String from, String to) {
  for (final e in files.list(from, recursive: true).orThrow()) {
    if (e.type != EntryType.file) continue;
    files.copy(e.path, p.join(to, p.relative(e.path, from: from))).orThrow();
  }
}

// -------------------------------------------------------------- publish-plan

/// Commits the plan, creates the labels and one sub-issue per chain, and
/// opens the draft feature PR into `dev`. Safe to re-run.
Future<GateResult> publishPlan(
  Workspace ws,
  String topic,
  GitHub gh,
  Say say, {
  required RepoFor repoFor,
  Board? board,
  AgentctlConfig? config,
  String Function(String rel)? read,
  Clock clock = const SystemClock(),
}) async {
  final plan = Plan.load(ws, topic);
  final issues = planIssues(ws, plan);
  if (issues.isNotEmpty) {
    return GateResult(
      'publish-plan',
      ok: false,
      summary: 'plan-check failed (${issues.length})',
      data: {'issues': issues.take(20).toList()},
    );
  }
  await board?.ensureReady().orThrow();
  final repo = repoFor(ws, read: read);
  final branch = featureBranch(topic);
  if (await repo.gitRepository.branch().orThrow() != branch) {
    throw GateError('publish-plan runs on $branch in the feature worktree');
  }
  final feature = featureIssueNumber(ws.read(plan.requirements));
  if (feature == null) {
    throw GateError(
      '${plan.requirements} has no GitHub issue — fill the **GitHub issue** cell',
    );
  }

  // Human chains have no measured actuals, so they don't count as planned.
  final plannedSteps = plan.chains
      .expand((c) => c.steps)
      .where((s) => !s.isHuman)
      .length;
  final plannedDays = config == null
      ? null
      : daysFor(plannedSteps, config.stepsPerDay);
  var requirementsDoc = ws.read(plan.requirements);
  requirementsDoc = setFrontmatterValue(
    requirementsDoc,
    'planned_steps',
    '$plannedSteps',
  );
  if (plannedDays != null) {
    requirementsDoc = setFrontmatterValue(
      requirementsDoc,
      'planned_days',
      '$plannedDays',
    );
  }
  ws.write(plan.requirements, requirementsDoc);

  if ((await repo.pending()).any((c) => c.path.startsWith('${plan.dir}/'))) {
    await repo.commit(
      subject: 'docs($topic): plan',
      body:
          '${plan.chains.length} chains, '
          '${plan.chains.fold(0, (n, c) => n + c.steps.length)} steps.',
      trailers: {'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(
        allowed: (path) => path.startsWith('${plan.dir}/'),
        include: (c) => c.path.startsWith('${plan.dir}/'),
      ),
    );
    say('✔ committed ${plan.dir}');
  }
  await repo.push(branch);

  for (final e in workflowLabels.entries) {
    await gh.ensureLabel(e.key, e.value.$1, e.value.$2).orThrow();
  }

  final templates = Templates(ws, read: read);
  final links = _Links(
    await repo.gitRepository.out(['remote', 'get-url', 'origin']).orThrow(),
    branch,
  );
  final chainLines = <String>[];
  int? previousChainIssue;
  // Before the feature's own fields move: chains start on its Start date.
  final (slots, priority) = await chainFields(board, plan, feature, config);
  for (final (i, c) in plan.chains.indexed) {
    var issue = await gh.findIssue(chainIssueTitle(topic, c.tag, '')).orThrow();
    if (issue == null) {
      issue = await createChainIssue(
        ws,
        plan,
        c,
        gh,
        feature,
        repoFor: repoFor,
        read: read,
      );
      say('✔ issue ${issue.url}');
    }
    for (final line in await syncChain(
      gh,
      board,
      tag: c.tag,
      feature: feature,
      issue: issue,
      pr: await gh.findPr(head: chainBranch(topic, c.tag)).orThrow(),
      blocker: previousChainIssue,
      slot: slots?[i],
      priority: priority,
    )) {
      say('✔ $line');
    }
    previousChainIssue = issue.number;
    chainLines.add('- [ ] ${c.tag} ${titleOfChain(c)} — #${issue.number}');
  }

  var pr = await gh.findPr(head: branch, base: 'dev').orThrow();
  final body =
      renderFeaturePr(ws, templates, topic, feature, chainLines.join('\n'))
          .replaceAll(
            '(${Plan.dirOf(topic)}/requirements.md)',
            '(${links.blob(plan.requirements)})',
          )
          .replaceAll(
            '(${Plan.dirOf(topic)}/plan.md)',
            '(${links.blob('${plan.dir}/plan.md')})',
          );
  if (pr == null) {
    pr = await gh
        .createPr(
          head: branch,
          base: 'dev',
          title: titleOfTopic(topic),
          body: body,
        )
        .orThrow();
    say('✔ draft PR ${pr.url}');
  } else {
    await gh.editPr(pr.number, body: body).orThrow();
  }
  if (await linkPr(gh, pr, feature)) say('✔ ${pr.url} linked to #$feature');

  if (board != null) {
    await board.setStatus(feature, BoardStatus.ready).orThrow();
    if (plannedDays != null) {
      final today = clock.now();
      final existing = await board.startDate(feature).orThrow();
      final start =
          existing ?? DateTime.utc(today.year, today.month, today.day);
      await board
          .setFields(
            feature,
            estimate: plannedDays,
            start: existing == null ? start : null,
            target: start.add(Duration(days: plannedDays - 1)),
          )
          .orThrow();
    }
  }
  return GateResult(
    'publish-plan',
    ok: true,
    summary: 'plan published: ${pr.url}',
    data: {'pr': pr.url, 'next': 'just chain TOPIC=$topic N=01'},
  );
}

/// Opens [chain]'s sub-issue from the `chain-issue` template, assigned to
/// you; its links point at files on the feature branch.
Future<Issue> createChainIssue(
  Workspace ws,
  Plan plan,
  Chain chain,
  GitHub gh,
  int feature, {
  required RepoFor repoFor,
  String Function(String rel)? read,
}) async {
  final links = _Links(
    await repoFor(ws).gitRepository
        .out(['remote', 'get-url', 'origin'])
        .orThrow(),
    featureBranch(plan.topic),
  );
  return gh
      .createIssue(
        title: chainIssueTitle(plan.topic, chain.tag, titleOfChain(chain)),
        body: Templates(ws, read: read).render('chain-issue', {
          'chain': chain.tag,
          'topic': plan.topic,
          'issue': '$feature',
          'chain_dir': chain.dir,
          'chain_dir_url': links.tree(chain.dir),
          'plan_url': links.blob('${plan.dir}/plan.md'),
          'requirements_url': links.blob(plan.requirements),
          'steps': [
            for (final s in chain.steps)
              '- [ ] [`${s.id}`](${links.blob(s.path)}) ${s.title}',
          ].join('\n'),
          'acceptance': _acceptanceFor(chain, ws.read(plan.requirements), ws),
        }),
        assignMe: true,
      )
      .orThrow();
}

String _acceptanceFor(Chain c, String requirements, Workspace ws) {
  final ids = {for (final s in c.steps) ...citedExamples(ws.read(s.path))};
  return acceptanceLines(requirements, ids);
}

class _Links {
  _Links(String remote, this.branch) : base = _repoUrl(remote);

  static String? _repoUrl(String remote) {
    final m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
        .firstMatch(remote);
    return m == null ? null : 'https://github.com/${m[1]}/${m[2]}';
  }

  final String? base;
  final String branch;

  String blob(String path) => base == null ? path : '$base/blob/$branch/$path';
  String tree(String path) => base == null ? path : '$base/tree/$branch/$path';
}

// ------------------------------------------------------------------ rollback

/// Undoes step [stepId] and everything after it. Before the chain PR merges:
/// reset the chain branch and force-push it (with lease). After: open a PR
/// into `feat-<topic>` reverting the step's commits from the kept branch.
Future<GateResult> rollback(
  Workspace ws,
  String topic,
  String stepId,
  GitHub gh,
  Say say, {
  required bool yes,
  required RepoFor repoFor,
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
    InProgress.clear(StatePaths.forTopic(topic).inProgress, files: ws.files);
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

// ------------------------------------------------------------ feature-finish

/// After `feat-<topic>` merged into dev: close the issues, delete the chain
/// and feature branches, and remove the worktree.
Future<GateResult> featureFinish(
  Workspace ws,
  String topic,
  GitHub gh,
  Say say, {
  required bool yes,
  required RepoFor repoFor,
  Board? board,
  StatePaths? state,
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
  final stateDir = state ?? StatePaths.forTopic(topic);
  final saved = saveRunRecords(stateDir, files: ws.files, [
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
  if (ws.files.exists(stateDir.trustedDir)) {
    await git.run([
      'worktree',
      'remove',
      '--force',
      stateDir.trustedDir,
    ]).orThrow();
  }
  ws.files.delete(stateDir.dir, recursive: true).orThrow();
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

// ---------------------------------------------------------------- env-check

/// Which env keys the bake has, without printing a single value: the env
/// file name, then per key whether the env file sets it and its length.
GateResult envCheck(Workspace ws) {
  final envDart = ws.read('packages/core/lib/src/config/env/env.dart');
  final file =
      RegExp(r"@Envied\(\s*path:\s*'([^']+)'").firstMatch(envDart)?[1] ??
      'env/.env.dev';
  final envName = RegExp(r'\.env\.(\w+)$').firstMatch(file)?[1] ?? '?';
  final keys = [
    for (final m in RegExp(r"varName:\s*'(\w+)'").allMatches(envDart)) m[1]!,
  ];
  final path = 'packages/core/$file';
  final values = <String, String>{};
  final envText = ws.files.read(ws.abs(path)).toNullable();
  if (envText != null) {
    for (final line in const LineSplitter().convert(envText)) {
      final m = RegExp(r'^\s*([A-Z0-9_]+)\s*=\s*(.*)$').firstMatch(line);
      if (m != null) values[m[1]!] = m[2]!.trim();
    }
  }
  final generated = ws.files.read(ws.abs(envGenerated)).getOrElse((_) => '');
  final rows = [
    for (final k in keys)
      '$k: ${values.containsKey(k) ? (values[k]!.isEmpty ? 'empty' : 'set, ${values[k]!.length} chars') : 'not in $file (default)'}',
  ];
  final missing = [
    for (final k in keys)
      if (!values.containsKey(k)) k,
  ];
  return GateResult(
    'env-check',
    ok: envText != null && generated.contains('class _Env'),
    summary:
        'ENV=$envName · $path ${envText != null ? 'exists' : 'MISSING'} · '
        'env.g.dart ${generated.contains('class _Env') ? 'generated' : 'MISSING — run just codegen'}',
    data: {'env': envName, 'keys': rows, 'defaulted': missing},
  );
}
