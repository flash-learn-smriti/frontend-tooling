/// Deterministic gates for the agent workflow. Every command prints one JSON
/// object and exits 0 (pass), 1 (fail) or 2 (usage / environment error).
library;

import 'dart:convert';
import 'dart:io';

import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;

import 'src/chain/presentation/chain_run.dart' show ChainRun;
import 'src/commands/agent_tools.dart';
import 'src/commands/bench.dart';
import 'src/commands/deps.dart';
import 'src/commands/docs_check.dart';
import 'src/commands/green.dart';
import 'src/commands/motion_check.dart';
import 'src/commands/orchestrator_gates.dart';
import 'src/commands/plan_check.dart';
import 'src/commands/polish.dart';
import 'src/commands/probe_context.dart';
import 'src/commands/red.dart';
import 'src/commands/snap.dart';
import 'src/commands/spec_docs.dart';
import 'src/core/di/injection.dart';
import 'src/core/di/run_scope.dart';
import 'src/core/failure_bridge.dart';
import 'src/estimates.dart';
import 'src/gate_cache.dart';
import 'src/github/data/repositories/board_repository.dart';
import 'src/github/domain/repositories/git_hub_repository_interface.dart';
import 'src/orchestrator/agent_settings.dart';
import 'src/orchestrator/claude.dart' show ClaudeCli;
import 'src/orchestrator/entry.dart';
import 'src/orchestrator/feature.dart';
import 'src/orchestrator/gate_override.dart';
import 'src/orchestrator/github.dart';
import 'src/orchestrator/locks.dart';
import 'src/orchestrator/milestones.dart';
import 'src/orchestrator/paths.dart';
import 'src/orchestrator/repo.dart' show Repo;
import 'src/orchestrator/retry.dart';
import 'src/orchestrator/roles.dart';
import 'src/orchestrator/sdk_manifest.dart';
import 'src/orchestrator/stack.dart';
import 'src/orchestrator/status.dart';
import 'src/orchestrator/tracking.dart';
import 'src/orchestrator/trusted_root.dart';
import 'src/result.dart';
import 'src/shell.dart';
import 'src/spec.dart';
import 'src/step_context.dart';
import 'src/workspace.dart';
import 'src/workspace/data/io_process_control.dart';
import 'src/workspace/data/repositories/config_repository.dart';
import 'src/workspace/data/repositories/git_repository.dart';
import 'src/workspace/data/system_clock.dart';
import 'src/workspace/domain/clock.dart';
import 'src/workspace/domain/repositories/git_repository_interface.dart';

const usage = '''
agentctl <command> [args]

Feature lifecycle (docs/workflow/agentic_workflow.md):
  publish-milestone <slug>           commit docs/milestones/<slug>.md to dev, then milestone, issues, board (main checkout)
  feature-start <topic> [issue] [--force] [--self-hosting]
                                     worktree ../<repo>-wk-<topic> on feat-<topic> from dev;
                                     --self-hosting: its agents may change tool/agentctl
  publish-plan <topic>               commit the plan, chain sub-issues, draft feature PR
  run-chain <topic> <NN> [--retry] [--override=<CC-SS>/<gate> --reason=<text>]
                                     one autonomous chain run (resumes where it stopped; --retry: run although nothing
                                     changed since its halt; --override: replace the halted step gate's verdict once)
  status <topic>                     what the run is doing: agent, gate, sleeping (until when) or DEAD
  feature-run <topic> [--retry]      run every chain that isn't ready or merged, in order
  restack <topic>                    merge lower chains up the stack after a merge or a hand fix
  gh-sync <topic>                    re-apply issue/PR links, board cards and fields, milestones, checklists
  rollback <topic> <CC-SS> [--yes]   undo a step: reset the chain branch, or a revert PR
  feature-finish <topic> [--yes]     after the merge into dev: close issues, board to Done, delete branches
  estimates                          median steps/day of the finished features, and the rate to plan with
  env-check                          which env keys the bake has — never their values
  dev-env                            a dummy .env.dev from .env.example, unless one exists
  sandbox-settings <role>            print the --settings an agent of <role> launches with
  probe-context <topic> <step> [--role=implementer] [--model=haiku]
                                     real claude -p runs (costs tokens): the starting context of each system-prompt variant

Gates (print one JSON object; exit 0 pass, 1 fail, 2 error):
  new-spec <name> [issue]            scaffold docs/specs/<name>/requirements.md
  plan-check <topic>                 validate plan.md + every step's frontmatter
  red <topic> <step> [--fix]         tests compile, planned cases exist, ≥1 fails
  green <topic> <step>               planned tests pass untouched, no stubs, verify ok
  snap <topic> <step>                render the step's declared goldens; stable, none undeclared
  polish <topic> <step> [--verify | --then-verify]
                                     format + fix + analyze (verify: test invariants; then-verify: both in one run)
  check <topic> <step> [--config=<path>]
                                     cases present, in scope, no forbid:, goldens declared, tests intact
  chain-gate <topic> <NN> --base=<sha> [--no-cache]
                                     workspace green + ≥90 % diff coverage since base; a package that passed on the same inputs is not re-run (AGENT_CACHE_DIR) unless --no-cache
  quick <topic> --since=<sha> [--require-new-test=<package dir>] [--allow-removed=<json file>]
                                     changed packages analyze clean and pass, no test removed
                                     or weakened (but the ones the file names); the package
                                     gained a test
  bench <topic> [--write-baseline]   report-only benchmark medians vs benchmark/baseline.json
  progress <topic> [<chain> <status>] refresh requirements.md Progress block
  t <test files>                     agents: run test files, list only failures (no raw flutter test)
  gen <package>                      agents: build_runner + gen-l10n in one package, errors only
  deps                               validate changed pubspecs, then flutter pub get (the post-edit hook; no sandbox)
  docs-check                         vault links, names, placement, frontmatter; no retired paths
  motion-check                       lib files that animate with no reduce-motion gate''';

Future<int> run(List<String> argv) async {
  if (argv.isEmpty || argv.first == '-h' || argv.first == '--help') {
    stdout.writeln(usage);
    return argv.isEmpty ? 2 : 0;
  }
  final command = argv.first;
  final args = argv.skip(1).where((a) => !a.startsWith('--')).toList();
  final flags = argv.where((a) => a.startsWith('--')).toSet();
  String flag(String name) {
    for (final f in flags) {
      if (f.startsWith('--$name=')) return f.substring(name.length + 3);
    }
    throw GateError('$command: missing --$name=<value>\n$usage');
  }

  String? optionalFlag(String name) {
    for (final f in flags) {
      if (f.startsWith('--$name=')) return f.substring(name.length + 3);
    }
    return null;
  }

  void say(String line) => stderr.writeln(line);

  String arg(int i, String name) => i < args.length
      ? args[i]
      : throw GateError('$command: missing <$name>\n$usage');

  var scopePushed = false;
  try {
    final ws = await Workspace.discover(const IoShell());
    configureDependencies(GetIt.instance);
    final clock = GetIt.instance<Clock>();
    final now = clock.now();
    Future<StepContext> step() => StepContext.load(
      ws,
      arg(0, 'topic'),
      arg(1, 'step'),
      git: GetIt.instance<GitRepositoryInterface>(),
    );

    final GateResult result;
    String topic = args.isEmpty ? '_' : args.first;
    String name = command;
    // Under self hosting these read config.yaml and the templates from the
    // trusted root.
    final root = _topicCommands.contains(command)
        ? await topicRoot(ws, arg(0, 'topic'))
        : null;
    final String Function(String)? read = root?.read;
    final config = ConfigRepository(
      p.join(root?.dir ?? ws.root, 'tool/agentctl/config.yaml'),
      files: ws.files,
    );
    // Lazy: a bad `budgets:` only matters to a command that talks to GitHub.
    late final retry = InfraRetry(
      budget: config.budgets().orThrow().infraRetry,
      log: say,
    );
    // Git resolves the container's retry; only `gh()` keeps the strict one.
    pushRunScope(
      GetIt.instance,
      ws: ws,
      retry: lenientRetry(() => retry, log: say),
    );
    scopePushed = true;
    GitHub gh() => GetIt.instance<GitHubRepositoryInterface>();
    GitRepositoryInterface git() => GetIt.instance<GitRepositoryInterface>();
    Repo repoFor(Workspace w, {String Function(String rel)? read}) =>
        Repo(w, git: GitRepository(w, retry), read: read);
    switch (command) {
      case 'sandbox-settings':
        final layout = await sandboxLayout(
          ws,
          await resolveFlutterSdk(ws.shell),
        );
        stdout.writeln(
          const JsonEncoder.withIndent('  ').convert(
            agentSettings(
              layout,
              role(arg(0, 'role')),
              tooling: '<state dir>/tooling',
            ),
          ),
        );
        return 0;
      case 'probe-context':
        stdout.writeln(
          await probeContext(
            ws,
            runnerFor:
                ({
                  required worktree,
                  required baseEnv,
                  required transcriptPath,
                  log,
                }) => ClaudeCli(
                  worktree: worktree,
                  baseEnv: baseEnv,
                  transcriptPath: transcriptPath,
                  clock: clock,
                  control: const IoProcessControl(SystemClock()),
                  files: ws.files,
                  log: log,
                ),
            topic: arg(0, 'topic'),
            stepId: arg(1, 'step'),
            roleName: optionalFlag('role') ?? 'implementer',
            model: optionalFlag('model') ?? 'haiku',
          ),
        );
        return 0;
      case 'status':
        final file = StatePaths.forTopic(arg(0, 'topic')).status;
        final record =
            StatusFile.read(file) ??
            (throw GateError('no run has written a status yet: $file'));
        final report = renderStatus(
          record,
          now: clock.now().toUtc(),
          alive: const IoProcessControl(SystemClock()).isAlive,
        );
        stdout.writeln(report.text);
        return report.dead ? 1 : 0;
      case 'run-chain':
        return await runChainCommand(
          ws,
          arg(0, 'topic'),
          _int(arg(1, 'chain')),
          retry: flags.contains('--retry'),
          gateOverride: flags.any((f) => f.startsWith('--override='))
              ? GateOverride(flag('override'), flag('reason'))
              : null,
        );
      case 'feature-run':
        arg(0, 'topic');
        final runConfig = config.board().orThrow();
        return await featureRun(
          ws,
          topic,
          gh: gh(),
          board: runConfig == null
              ? null
              : BoardRepository(ws, runConfig.board, retry: retry),
          say: say,
          runChain: (n) =>
              runChainCommand(ws, topic, n, retry: flags.contains('--retry')),
        );
      case 'restack':
        await requireTools(ws);
        arg(0, 'topic');
        final restackConfig = config.board().orThrow();
        final List<String> lines;
        final restackLock = _lockTopic(topic);
        try {
          lines = await restack(
            ws,
            topic,
            Plan.load(ws, topic),
            gh(),
            board: restackConfig == null
                ? null
                : BoardRepository(ws, restackConfig.board, retry: retry),
            repo: repoFor(ws),
          );
        } finally {
          restackLock.release();
        }
        result = GateResult(
          'restack',
          ok: true,
          summary: lines.isEmpty ? 'the stack is up to date' : lines.join('\n'),
        );
      case 'gh-sync':
        await requireTools(ws);
        final syncConfig = config.board().orThrow();
        result = await ghSync(
          ws,
          arg(0, 'topic'),
          gh(),
          say,
          board: syncConfig == null
              ? null
              : BoardRepository(ws, syncConfig.board, retry: retry),
          config: syncConfig,
          read: read,
          repoFor: repoFor,
        );
      case 'publish-milestone':
        await requireTools(ws);
        final boardConfig =
            config.board().orThrow() ??
            (throw GateError(
              'tool/agentctl/config.yaml not found — publish-milestone needs the board config',
            ));
        result = await publishMilestone(
          ws,
          arg(0, 'slug'),
          gh: gh(),
          board: BoardRepository(ws, boardConfig.board, retry: retry),
          config: boardConfig,
          repo: repoFor(ws),
          say: say,
        );
      case 'feature-start':
        await requireTools(ws);
        final startConfig = config.board().orThrow();
        final startSdk = await resolveFlutterSdk(ws.shell);
        // Records the SDK's manifest the first time this version is seen.
        await requireSdkUnchanged(ws.shell, startSdk);
        result = await featureStart(
          ws,
          arg(0, 'topic'),
          args.length > 1 ? args[1] : null,
          startSdk,
          say,
          gh: gh(),
          board: startConfig == null
              ? null
              : BoardRepository(ws, startConfig.board, retry: retry),
          repoFor: repoFor,
          force: flags.contains('--force'),
          selfHosting: flags.contains('--self-hosting'),
        );
      case 'publish-plan':
        await requireTools(ws);
        final planConfig = config.board().orThrow();
        result = await publishPlan(
          ws,
          arg(0, 'topic'),
          gh(),
          say,
          board: planConfig == null
              ? null
              : BoardRepository(ws, planConfig.board, retry: retry),
          config: planConfig,
          read: read,
          repoFor: repoFor,
          clock: clock,
        );
      case 'rollback':
        await requireTools(ws);
        final rollbackLock = _lockTopic(arg(0, 'topic'));
        try {
          result = await rollback(
            ws,
            arg(0, 'topic'),
            arg(1, 'step'),
            gh(),
            say,
            yes: flags.contains('--yes'),
            repoFor: repoFor,
          );
        } finally {
          rollbackLock.release();
        }
      case 'feature-finish':
        await requireTools(ws);
        final finishConfig = config.board().orThrow();
        final finishLock = _lockTopic(arg(0, 'topic'));
        try {
          result = await featureFinish(
            ws,
            arg(0, 'topic'),
            gh(),
            say,
            yes: flags.contains('--yes'),
            board: finishConfig == null
                ? null
                : BoardRepository(ws, finishConfig.board, retry: retry),
            repoFor: repoFor,
          );
        } finally {
          finishLock.release();
        }
      case 'estimates':
        result = estimates(
          ws,
          configured: config.board().orThrow()?.stepsPerDay ?? 10,
        );
      case 'env-check':
        result = envCheck(ws);
      case 'dev-env':
        final wrote = writeDummyEnv(ws);
        result = GateResult(
          'dev-env',
          ok: ws.exists('$envDir/.env.dev'),
          summary: wrote
              ? '$envDir/.env.dev from .env.example (dummy values, no secrets)'
              : '$envDir/.env.dev ${ws.exists('$envDir/.env.dev') ? 'exists, left alone' : 'not written: no .env.example'}',
        );
      case 'check':
        name = '${arg(1, 'step')}-check';
        result = await check(
          await step(),
          configPath: optionalFlag('config'),
          selfHosting: Platform.environment['AGENT_SELF_HOSTING'] == '1',
        );
      case 'chain-gate':
        name = 'chain-gate-${arg(1, 'chain')}';
        final cacheDir = Platform.environment['AGENT_CACHE_DIR'];
        result = await workspaceGate(
          ws,
          git(),
          'chain-gate',
          flag('base'),
          cache: cacheDir == null || cacheDir.isEmpty
              ? null
              : GateCache(cacheDir, arg(1, 'chain'), files: ws.files),
          noCache: flags.contains('--no-cache'),
        );
      case 'quick':
        final require = optionalFlag('require-new-test');
        final allow = optionalFlag('allow-removed');
        result = await quick(
          ws,
          git(),
          flag('since'),
          requireNewTest: require,
          allowRemoved: allow == null ? const {} : readAllowRemoved(allow),
        );
      case 'new-spec':
        topic = arg(0, 'name');
        result = await newSpec(
          ws,
          git(),
          topic,
          args.length > 1 ? args[1] : null,
          now,
        );
      case 'plan-check':
        result = planCheck(ws, arg(0, 'topic'));
      case 'red':
        final fix = flags.contains('--fix');
        name = '${arg(1, 'step')}-${fix ? 'red-fix' : 'red'}';
        result = await red(await step(), fix: fix);
      case 'green':
        name = '${arg(1, 'step')}-green';
        result = await green(await step());
      case 'snap':
        name = '${arg(1, 'step')}-snap';
        result = await snap(await step());
      case 'bench':
        result = await bench(
          ws,
          writeBaseline: flags.contains('--write-baseline'),
        );
      case 'polish':
        final verify = flags.contains('--verify');
        result = verify
            ? await polishVerify(await step())
            : await polish(
                await step(),
                thenVerify: flags.contains('--then-verify'),
              );
        name = '${arg(1, 'step')}-${result.gate}';
      case 't':
        result = await testFiles(ws, args);
      case 'gen':
        result = await generate(ws, arg(0, 'package'));
      case 'deps':
        result = await deps(
          ws,
          selfHosting: Platform.environment['AGENT_SELF_HOSTING'] == '1',
        );
      case 'docs-check':
        result = await docsCheck(ws);
      case 'motion-check':
        result = motionCheckGate(ws);
      case 'progress':
        result = await progress(
          ws,
          git(),
          arg(0, 'topic'),
          now,
          chain: args.length > 1 ? _int(args[1]) : null,
          status: args.length > 2 ? args[2] : null,
        );
      default:
        throw GateError('unknown command "$command"\n$usage');
    }
    final report = ws.exists(Plan.dirOf(topic))
        ? writeReport(ws.root, topic, name, result, files: ws.files)
        : null;
    stdout.writeln(jsonEncode(result.toJson(report: report)));
    return result.ok ? 0 : 1;
  } on RestartNeeded catch (e) {
    stderr.writeln('${e.reason}; restarting from the trusted root');
    return ChainRun.restartCode;
  } on GateError catch (e) {
    stdout.writeln(
      jsonEncode({'gate': command, 'ok': false, 'error': e.message}),
    );
    return 2;
  } finally {
    if (scopePushed) await GetIt.instance.popScope();
  }
}

/// Commands about one topic that talk to GitHub; `just` runs them through
/// `tool/agentctl_trusted.sh`.
const _topicCommands = {
  'feature-run',
  'restack',
  'gh-sync',
  'publish-plan',
  'rollback',
  'feature-finish',
};

/// A chain run on [topic] must not overlap a restack, rollback or finish.
RunLock _lockTopic(String topic) =>
    RunLock.acquire(StatePaths.forTopic(topic).runLock);

int _int(String s) =>
    int.tryParse(s) ?? (throw GateError('"$s" is not a chain number'));
