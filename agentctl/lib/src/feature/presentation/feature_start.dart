import 'package:path/path.dart' as p;

import '../../chain/domain/state_paths.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../gates/domain/coverage.dart';
import '../../gates/domain/deps.dart' show markResolved;
import '../../github/domain/repositories/board_repository_interface.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../plan/domain/spec.dart';
import '../../plan/domain/spec_docs.dart' show setFrontmatterValue;
import '../../workspace/domain/clock.dart';
import '../../workspace/domain/host_environment.dart';
import '../../workspace/domain/native_assets.dart';
import '../../workspace/domain/repo.dart';
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/local_env.dart';
import 'lifecycle.dart';
import 'local_env_files.dart';

/// Creates `<repo>-wk-<topic>` on `feat-<topic>` from `origin/dev`, moves the
/// spec in, gives it the main checkout's `.env.dev` and TLS certificate
/// ([copyLocalEnv]), resolves dependencies and runs codegen. [selfHosting]
/// writes `self_hosting: true` into the new requirements.md, then measures
/// `tool/agentctl`'s line coverage and commits it as `coverage_floor`.
Future<GateResult> featureStart(
  Workspace ws,
  String topic,
  String? issue,
  String sdk,
  Say say, {
  required RepoFor repoFor,
  required HostEnvironment host,
  required Clock clock,
  GitHubRepositoryInterface? gh,
  BoardRepositoryInterface? board,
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

  final env = {'PATH': '$sdk/bin:${host['PATH']}', 'ENV': 'dev'};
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
  markResolved(wtWs, clock: clock);
  await seedNativeAssets(wtWs, wtRepo.gitRepository);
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

  final requirements = '$spec/requirements.md';
  if (selfHosting &&
      frontmatterNumber(wtWs.read(requirements), 'coverage_floor') == null) {
    final measured = await measureCoverage(wtWs, 'tool/agentctl');
    if (!measured.ok) {
      throw GateError('agentctl coverage failed: ${measured.summary}');
    }
    final percent = (measured.data['percent'] as num).toDouble();
    wtWs.write(
      requirements,
      setFrontmatterValue(
        wtWs.read(requirements),
        'coverage_floor',
        percent.toStringAsFixed(1),
      ),
    );
    await wtRepo.commit(
      subject: 'docs($topic): agentctl coverage floor',
      trailers: {'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(allowed: (path) => path.startsWith('$spec/')),
    );
    await wtRepo.push(branch);
    say(
      '✔ coverage_floor: ${percent.toStringAsFixed(1)} '
      '(tool/agentctl line coverage)',
    );
  }

  final mono = p.dirname(ws.root);
  final ignored = await repoFor(Workspace(mono, ws.shell, files: ws.files))
      .gitRepository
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

/// Copies the spec at [dir] from the main checkout into the worktree, then
/// deletes the original unless git tracks it, so a draft can't be committed
/// to `dev` or drift from the worktree's copy. True when it was deleted.
Future<bool> moveSpec(
  Workspace from,
  Workspace to,
  String dir, {
  required RepoFor repoFor,
}) async {
  copyDir(from.files, from.abs(dir), to.abs(dir));
  final tracked = await repoFor(from).gitRepository
      .run(['ls-files', '--', dir])
      .orThrow();
  if (tracked.stdout.trim().isNotEmpty) return false;
  from.files.delete(from.abs(dir), recursive: true).orThrow();
  return true;
}
