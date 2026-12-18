import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/feature/presentation/lifecycle.dart';
import 'package:agentctl/src/feature/presentation/local_env_files.dart';
import 'package:agentctl/src/gates/domain/coverage.dart';
import 'package:agentctl/src/gates/domain/deps.dart' show markResolved;
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart'
    show setFrontmatterValue;
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/native_assets.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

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
  final int? issueNumber = issue == null ? null : int.tryParse(issue);
  List<int> forcedPast = <int>[];
  if (issueNumber != null && gh != null) {
    final GateResult? refusal = await checkBlockers(
      gh,
      issueNumber,
      force: force,
    );
    if (refusal != null) {
      return refusal;
    }
    if (force) {
      forcedPast = <int>[
        for (final Issue b in await openBlockers(gh, issueNumber)) b.number,
      ];
      if (forcedPast.isNotEmpty) {
        say('⚠ forced past ${forcedPast.map((int n) => '#$n').join(', ')}');
      }
    }
    await board?.ensureReady().orThrow();
  }
  final Repo repo = repoFor(ws);
  final String wt = worktreePathFor(ws.root, topic);
  final String branch = featureBranch(topic);
  await repo.fetch();

  if (!ws.files.exists(wt)) {
    final bool remote = await repo.remoteBranchExists(branch);
    final bool local = await repo.gitRepository.branchExists(branch).orThrow();
    await repo.gitRepository.out(<String>[
      'worktree',
      'add',
      if (!remote && !local) ...<String>[
        '-b',
        branch,
        wt,
        'origin/dev',
      ] else ...<String>[wt, branch],
    ]).orThrow();
    say('✔ worktree $wt on $branch');
  } else {
    say('• worktree $wt already exists');
  }
  final Workspace wtWs = Workspace(wt, ws.shell, files: ws.files);
  final Repo wtRepo = repoFor(wtWs);

  final String spec = Plan.dirOf(topic);
  if (!wtWs.exists('$spec/requirements.md')) {
    if (ws.exists('$spec/requirements.md')) {
      final bool moved = await moveSpec(ws, wtWs, spec, repoFor: repoFor);
      say(
        moved
            ? '✔ moved $spec in from ${ws.root}'
            : '✔ copied $spec from ${ws.root} (it is tracked there, so it stays)',
      );
    } else {
      final ProcResult r = await ws.run('dart', <String>[
        'run',
        'tool/agentctl/bin/agentctl.dart',
        'new-spec',
        topic,
        ?issue,
      ], cwd: wt);
      if (!r.ok) {
        throw GateError('new-spec failed: ${r.output}');
      }
      say('✔ created $spec/requirements.md — fill it in before /plan-feature');
    }
    if (issueNumber != null && gh != null) {
      final String path = '$spec/requirements.md';
      wtWs.write(
        path,
        applyStartInfo(
          wtWs.read(path),
          await readStartInfo(gh, issueNumber, forcedPast: forcedPast),
        ),
      );
    }
    if (selfHosting) {
      final String path = '$spec/requirements.md';
      wtWs.write(
        path,
        setFrontmatterValue(wtWs.read(path), 'self_hosting', 'true'),
      );
    }
    await wtRepo.commit(
      subject: 'docs($topic): requirements',
      trailers: <String, String>{'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(allowed: (String path) => path.startsWith('$spec/')),
    );
  }
  await wtRepo.push(branch);
  if (issueNumber != null) {
    await startOnBoard(board, issueNumber);
  }

  for (final String line in copyLocalEnv(ws, wtWs)) {
    say('✔ $line');
  }
  final ProcResult generated = await wtRepo.gitRepository.run(<String>[
    'ls-files',
    '--error-unmatch',
    envGenerated,
  ]).orThrow();
  if (generated.ok) {
    await wtRepo.gitRepository.out(<String>[
      'update-index',
      '--skip-worktree',
      envGenerated,
    ]).orThrow();
  }

  final Map<String, String> env = <String, String>{
    'PATH': '$sdk/bin:${host['PATH']}',
    'ENV': 'dev',
  };
  for (final (String cmd, List<String> args) in <(String, List<String>)>[
    ('flutter', <String>['pub', 'get']),
    ('just', <String>['codegen']),
  ]) {
    say('… $cmd ${args.join(' ')}');
    final ProcResult r = await ws.shell.runWithEnv(
      cmd,
      args,
      cwd: wt,
      env: env,
    );
    if (!r.ok) {
      throw GateError('$cmd ${args.join(' ')} failed:\n${tail(r.output, 30)}');
    }
  }
  markResolved(wtWs, clock: clock);
  await seedNativeAssets(wtWs, wtRepo.gitRepository);
  // ponytail: Runs `just format` after codegen because codegen emits
  // unformatted code over the committed, formatted files.
  await ws.shell.runWithEnv('just', <String>['format'], cwd: wt, env: env);
  if ((await wtRepo.pending()).isNotEmpty) {
    await wtRepo.commit(
      subject: 'chore($topic): regenerate code',
      body: 'Codegen output at feature start (ENV=dev).',
      trailers: <String, String>{'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(
        allowed: (String path) =>
            path.startsWith('packages/') ||
            path.startsWith('apps/') ||
            path == 'pubspec.lock',
      ),
    );
    await wtRepo.push(branch);
    say('✔ committed regenerated code that was stale on dev');
  }

  final String requirements = '$spec/requirements.md';
  if (selfHosting &&
      frontmatterNumber(wtWs.read(requirements), 'coverage_floor') == null) {
    final GateResult measured = await measureCoverage(wtWs, 'tool/agentctl');
    if (!measured.ok) {
      throw GateError('agentctl coverage failed: ${measured.summary}');
    }
    final double percent = (measured.data['percent']! as num).toDouble();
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
      trailers: <String, String>{'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(allowed: (String path) => path.startsWith('$spec/')),
    );
    await wtRepo.push(branch);
    say(
      '✔ coverage_floor: ${percent.toStringAsFixed(1)} '
      '(tool/agentctl line coverage)',
    );
  }

  final String mono = p.dirname(ws.root);
  final ProcResult ignored = await repoFor(
    Workspace(mono, ws.shell, files: ws.files),
  ).gitRepository.run(<String>['check-ignore', '-q', wt]).orThrow();
  if (!ignored.ok) {
    say(
      '⚠ ${p.basename(wt)} is not git-ignored in $mono — add "*-wk-*/" to its .gitignore',
    );
  }
  return GateResult(
    'feature-start',
    ok: true,
    summary: 'worktree ready: $wt',
    data: <String, Object?>{
      'worktree': wt,
      'branch': branch,
      'next':
          'cd $wt && claude, then /plan-feature $topic, then just publish-plan TOPIC=$topic',
    },
  );
}

Future<bool> moveSpec(
  Workspace from,
  Workspace to,
  String dir, {
  required RepoFor repoFor,
}) async {
  copyDir(from.files, from.abs(dir), to.abs(dir));
  final ProcResult tracked = await repoFor(from).gitRepository
      .run(<String>['ls-files', '--', dir])
      .orThrow();
  if (tracked.stdout.trim().isNotEmpty) {
    return false;
  }
  from.files.delete(from.abs(dir), recursive: true).orThrow();
  return true;
}
