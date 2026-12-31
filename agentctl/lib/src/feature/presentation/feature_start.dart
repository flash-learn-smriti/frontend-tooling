import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/feature/presentation/lifecycle.dart';
import 'package:agentctl/src/feature/presentation/local_env_files.dart';
import 'package:agentctl/src/feature/presentation/mise_trust.dart';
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
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/native_assets.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

// quality-ignore: parameter-count — featureStart is the command entry point and its repo factory, host, clock, GitHub and board ports are injected separately
// quality-ignore: dependency-fan-out — _FeatureStart runs the requirements seeding and code preparation phases of one worktree, and both read the same workspace, repo and clock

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
    forcedPast = await _forcedBlockers(gh, issueNumber, force: force, say: say);
    await board?.ensureReady().orThrow();
  }
  final Repo repo = repoFor(ws);
  final String wt = worktreePathFor(ws.root, topic);
  await repo.fetch();

  if (ws.files.exists(wt)) {
    say('• worktree $wt already exists');
  } else {
    await _addWorktree(repo, wt, featureBranch(topic), say);
  }
  final Workspace wtWs = Workspace(wt, ws.shell, files: ws.files);
  await trustWorktreeMise(wtWs, say);
  final _FeatureStart start = _FeatureStart(
    ws: ws,
    wtWs: wtWs,
    wtRepo: repoFor(wtWs),
    wt: wt,
    topic: topic,
    issue: issue,
    issueNumber: issueNumber,
    forcedPast: forcedPast,
    sdk: sdk,
    say: say,
    repoFor: repoFor,
    host: host,
    clock: clock,
    gh: gh,
    board: board,
    selfHosting: selfHosting,
  );
  await start.seedRequirements();
  await start.publish();
  await start.prepareCode();
  await start.recordCoverage();
  await start.warnIfNotIgnored();
  return GateResult(
    'feature-start',
    ok: true,
    summary: 'worktree ready: $wt',
    data: <String, Object?>{
      'worktree': wt,
      'branch': featureBranch(topic),
      'next':
          'cd $wt && claude, then /agentctl:plan-feature $topic, then just publish-plan TOPIC=$topic',
    },
  );
}

Future<List<int>> _forcedBlockers(
  GitHubRepositoryInterface gh,
  int issueNumber, {
  required bool force,
  required Say say,
}) async {
  if (!force) {
    return <int>[];
  }
  final List<int> forcedPast = <int>[
    for (final Issue b in await openBlockers(gh, issueNumber)) b.number,
  ];
  if (forcedPast.isNotEmpty) {
    say('⚠ forced past ${forcedPast.map((int n) => '#$n').join(', ')}');
  }
  return forcedPast;
}

Future<void> _addWorktree(Repo repo, String wt, String branch, Say say) async {
  final bool remote = await repo.remoteBranchExists(branch);
  final bool local = await repo.gitRepository.branchExists(branch).orThrow();
  await repo.gitRepository.out(<String>[
    'worktree',
    'add',
    if (!remote && !local) ...<String>[
      '-b',
      branch,
      wt,
      'origin/${HostProfile.current.baseBranch}',
    ] else ...<String>[wt, branch],
  ]).orThrow();
  say('✔ worktree $wt on $branch');
}

class _FeatureStart {
  _FeatureStart({
    required this.ws,
    required this.wtWs,
    required this.wtRepo,
    required this.wt,
    required this.topic,
    required this.issue,
    required this.issueNumber,
    required this.forcedPast,
    required this.sdk,
    required this.say,
    required this.repoFor,
    required this.host,
    required this.clock,
    required this.gh,
    required this.board,
    required this.selfHosting,
  });

  final Workspace ws;
  final Workspace wtWs;
  final Repo wtRepo;
  final String wt;
  final String topic;
  final String? issue;
  final int? issueNumber;
  final List<int> forcedPast;
  final String sdk;
  final Say say;
  final RepoFor repoFor;
  final HostEnvironment host;
  final Clock clock;
  final GitHubRepositoryInterface? gh;
  final BoardRepositoryInterface? board;
  final bool selfHosting;

  String get spec => Plan.dirOf(topic);

  String get branch => featureBranch(topic);

  String get requirements => '$spec/requirements.md';

  Future<void> seedRequirements() async {
    if (wtWs.exists(requirements)) {
      return;
    }
    if (ws.exists(requirements)) {
      final bool moved = await moveSpec(ws, wtWs, spec, repoFor: repoFor);
      say(
        moved
            ? '✔ moved $spec in from ${ws.root}'
            : '✔ copied $spec from ${ws.root} (it is tracked there, so it stays)',
      );
    } else {
      await _newSpec();
    }
    if (issueNumber != null && gh != null) {
      wtWs.write(
        requirements,
        applyStartInfo(
          wtWs.read(requirements),
          await readStartInfo(gh!, issueNumber!, forcedPast: forcedPast),
        ),
      );
    }
    if (selfHosting) {
      wtWs.write(
        requirements,
        setFrontmatterValue(wtWs.read(requirements), 'self_hosting', 'true'),
      );
    }
    await wtRepo.commit(
      subject: 'docs($topic): requirements',
      trailers: <String, String>{'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(allowed: (String path) => path.startsWith('$spec/')),
    );
  }

  Future<void> _newSpec() async {
    final ProcResult r = await ws.run('dart', <String>[
      'run',
      HostProfile.current.agentctlPath('bin/agentctl.dart'),
      'new-spec',
      topic,
      ?issue,
    ], cwd: wt);
    if (!r.ok) {
      throw GateError('new-spec failed: ${r.output}');
    }
    say(
      '✔ created $spec/requirements.md — fill it in before /agentctl:plan-feature',
    );
  }

  Future<void> publish() async {
    await wtRepo.push(branch);
    if (issueNumber != null) {
      await startOnBoard(board, issueNumber!);
    }
    for (final String line in copyLocalEnv(ws, wtWs)) {
      say('✔ $line');
    }
  }

  Future<void> prepareCode() async {
    final Map<String, String> env = <String, String>{
      'PATH': '$sdk/bin:${host['PATH']}',
    };
    final Recipes recipes = HostProfile.current.commands;
    await _runCodegen(recipes, env);
    markResolved(wtWs, clock: clock);
    await seedNativeAssets(wtWs, wtRepo.gitRepository);
    await _format(recipes, env);
    await _commitRegenerated();
  }

  Future<void> _runCodegen(Recipes recipes, Map<String, String> env) async {
    for (final (String cmd, List<String> args) in <(String, List<String>)>[
      (recipes.deps.executable, recipes.deps.arguments),
      if (recipes.codegen case final Recipe codegen?)
        (codegen.executable, codegen.arguments),
    ]) {
      say('… $cmd ${args.join(' ')}');
      final ProcResult r = await ws.shell.runWithEnv(
        cmd,
        args,
        cwd: wt,
        env: env,
      );
      if (!r.ok) {
        throw GateError(
          '$cmd ${args.join(' ')} failed:\n${tail(r.output, 30)}',
        );
      }
    }
  }

  Future<void> _format(Recipes recipes, Map<String, String> env) async {
    // ponytail: Runs the format recipe after codegen because codegen emits
    // unformatted code over the committed, formatted files.
    if (recipes.format case final Recipe format?) {
      await ws.shell.runWithEnv(
        format.executable,
        format.arguments,
        cwd: wt,
        env: env,
      );
    }
  }

  Future<void> _commitRegenerated() async {
    if ((await wtRepo.pending()).isEmpty) {
      return;
    }
    await wtRepo.commit(
      subject: 'chore($topic): regenerate code',
      body: 'Codegen output at feature start.',
      trailers: <String, String>{'Topic': topic, 'Phase': 'plan'},
      scope: CommitScope(
        allowed: (String path) =>
            HostProfile.current.inPackages(path) || path == 'pubspec.lock',
      ),
    );
    await wtRepo.push(branch);
    say(
      '✔ committed regenerated code that was stale on ${HostProfile.current.baseBranch}',
    );
  }

  Future<void> recordCoverage() async {
    if (!selfHosting ||
        frontmatterNumber(wtWs.read(requirements), 'coverage_floor') != null) {
      return;
    }
    final GateResult measured = await measureCoverage(
      wtWs,
      HostProfile.current.agentctlDir,
    );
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
      '(${HostProfile.current.agentctlDir} line coverage)',
    );
  }

  Future<void> warnIfNotIgnored() async {
    final String mono = p.dirname(ws.root);
    final ProcResult ignored = await repoFor(
      Workspace(mono, ws.shell, files: ws.files),
    ).gitRepository.run(<String>['check-ignore', '-q', wt]).orThrow();
    if (!ignored.ok) {
      say(
        '⚠ ${p.basename(wt)} is not git-ignored in $mono — add "*-wk-*/" to its .gitignore',
      );
    }
  }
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
