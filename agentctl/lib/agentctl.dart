/// Deterministic gates for the agent workflow. Every command prints one JSON
/// object and exits 0 (pass), 1 (fail) or 2 (usage / environment error).
library;

import 'dart:convert';
import 'dart:io';

import 'src/commands/bench.dart';
import 'src/commands/chain.dart';
import 'src/commands/commit.dart';
import 'src/commands/coverage.dart';
import 'src/commands/docs_check.dart';
import 'src/commands/motion_check.dart';
import 'src/commands/green.dart';
import 'src/commands/orchestrator_gates.dart';
import 'src/commands/plan_check.dart';
import 'src/commands/polish.dart';
import 'src/commands/preflight.dart';
import 'src/commands/red.dart';
import 'src/commands/snap.dart';
import 'src/commands/spec_docs.dart';
import 'src/config.dart';
import 'src/estimates.dart';
import 'src/orchestrator/agent_settings.dart';
import 'src/orchestrator/board.dart';
import 'src/orchestrator/entry.dart';
import 'src/orchestrator/feature.dart';
import 'src/orchestrator/github.dart';
import 'src/orchestrator/milestones.dart';
import 'src/orchestrator/paths.dart';
import 'src/orchestrator/roles.dart';
import 'src/orchestrator/stack.dart';
import 'src/orchestrator/tracking.dart';
import 'src/result.dart';
import 'src/shell.dart';
import 'src/step_context.dart';
import 'src/spec.dart';
import 'src/workspace.dart';

const usage = '''
agentctl <command> [args]

Feature lifecycle (docs/workflow/agentic_workflow.md):
  publish-milestone <slug>           commit docs/milestones/<slug>.md to dev, then milestone, issues, board (main checkout)
  feature-start <topic> [issue] [--force]  worktree ../<repo>-wk-<topic> on feat-<topic> from dev
  publish-plan <topic>               commit the plan, chain sub-issues, draft feature PR
  run-chain <topic> <NN>             one autonomous chain run (resumes where it stopped)
  feature-run <topic>                run every chain that isn't ready or merged, in order
  restack <topic>                    merge lower chains up the stack after a merge or a hand fix
  gh-sync <topic>                    re-apply issue/PR links, board cards and fields, milestones, checklists
  rollback <topic> <CC-SS> [--yes]   undo a step: reset the chain branch, or a revert PR
  feature-finish <topic> [--yes]     after the merge into dev: close issues, board to Done, delete branches
  estimates                          median steps/day of the finished features, and the rate to plan with
  env-check                          which env keys the bake has — never their values
  dev-env                            a dummy .env.dev from .env.example, unless one exists
  sandbox-settings <role>            print the --settings an agent of <role> launches with

Gates (print one JSON object; exit 0 pass, 1 fail, 2 error):
  new-spec <name> [issue]            scaffold docs/specs/<name>/requirements.md
  plan-check <topic>                 validate plan.md + every step's frontmatter
  red <topic> <step> [--fix]         tests compile, planned cases exist, ≥1 fails
  green <topic> <step>               planned tests pass untouched, no stubs, verify ok
  snap <topic> <step>                render the step's declared goldens; stable, none undeclared
  polish <topic> <step> [--verify]   format + fix + analyze (verify: test invariants)
  check <topic> <step>               cases present, in scope, no forbid:, goldens declared, tests intact
  goal <topic> <NN> <G> --base=<sha> workspace green + ≥90 % diff coverage since base
  chain-gate <topic> <NN> --base=<sha>   the same over the whole chain
  pin <topic> <package> --base=<sha> new failing tests pin a review finding
  pkg-green <topic> <package> --since=<sha>  package green, tests untouched since sha
  quick <topic> --since=<sha>        changed packages analyze clean and pass
  bench <topic> [--write-baseline]   report-only benchmark medians vs benchmark/baseline.json
  progress <topic> [<chain> <status>] refresh requirements.md Progress block
  docs-check                         vault links, names, placement, frontmatter; no retired paths
  motion-check                       lib files that animate with no reduce-motion gate

Old /run-chain workflow (kept until feat/refactor_keyboard_shortcut is done):
  preflight <topic> <chain>          branch, clean tree, step states for a chain
  commit <topic> <step|chain> <red|red-fix|impl|review>
  chain <topic> <chain>              just test + lint + format + coverage
  coverage <topic> <chain|all>       ≥90 % line coverage on changed lib files''';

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

  void say(String line) => stderr.writeln(line);

  String arg(int i, String name) => i < args.length
      ? args[i]
      : throw GateError('$command: missing <$name>\n$usage');

  try {
    final ws = await Workspace.discover(const IoShell());
    final now = DateTime.now();
    Future<StepContext> step() =>
        StepContext.load(ws, arg(0, 'topic'), arg(1, 'step'));

    final GateResult result;
    String topic = args.isEmpty ? '_' : args.first;
    String name = command;
    GitHub gh() => GhCli(ws.shell, ws.root);
    switch (command) {
      case 'sandbox-settings':
        final layout = await sandboxLayout(
          ws,
          await resolveFlutterSdk(ws.shell),
        );
        stdout.writeln(
          const JsonEncoder.withIndent('  ')
              .convert(agentSettings(layout, role(arg(0, 'role')))),
        );
        return 0;
      case 'run-chain':
        return await runChainCommand(
          ws,
          arg(0, 'topic'),
          _int(arg(1, 'chain')),
        );
      case 'feature-run':
        arg(0, 'topic');
        final runConfig = AgentctlConfig.load(ws);
        return await featureRun(
          ws,
          topic,
          gh: gh(),
          board: runConfig == null
              ? null
              : GhBoard(ws.shell, ws.root, runConfig.board),
          say: say,
          runChain: (n) => runChainCommand(ws, topic, n),
        );
      case 'restack':
        await requireTools(ws);
        arg(0, 'topic');
        final restackConfig = AgentctlConfig.load(ws);
        final lines = await restack(
          ws,
          topic,
          Plan.load(ws, topic),
          gh(),
          board: restackConfig == null
              ? null
              : GhBoard(ws.shell, ws.root, restackConfig.board),
        );
        result = GateResult(
          'restack',
          ok: true,
          summary: lines.isEmpty ? 'the stack is up to date' : lines.join('\n'),
        );
      case 'gh-sync':
        await requireTools(ws);
        final syncConfig = AgentctlConfig.load(ws);
        result = await ghSync(
          ws,
          arg(0, 'topic'),
          gh(),
          say,
          board: syncConfig == null
              ? null
              : GhBoard(ws.shell, ws.root, syncConfig.board),
          config: syncConfig,
        );
      case 'publish-milestone':
        await requireTools(ws);
        final config =
            AgentctlConfig.load(ws) ??
            (throw GateError(
              'tool/agentctl/config.yaml not found — publish-milestone needs the board config',
            ));
        result = await publishMilestone(
          ws,
          arg(0, 'slug'),
          gh: gh(),
          board: GhBoard(ws.shell, ws.root, config.board),
          config: config,
          say: say,
        );
      case 'feature-start':
        await requireTools(ws);
        final startConfig = AgentctlConfig.load(ws);
        result = await featureStart(
          ws,
          arg(0, 'topic'),
          args.length > 1 ? args[1] : null,
          await resolveFlutterSdk(ws.shell),
          say,
          gh: gh(),
          board: startConfig == null
              ? null
              : GhBoard(ws.shell, ws.root, startConfig.board),
          force: flags.contains('--force'),
        );
      case 'publish-plan':
        await requireTools(ws);
        final planConfig = AgentctlConfig.load(ws);
        result = await publishPlan(
          ws,
          arg(0, 'topic'),
          gh(),
          say,
          board: planConfig == null
              ? null
              : GhBoard(ws.shell, ws.root, planConfig.board),
          config: planConfig,
        );
      case 'rollback':
        await requireTools(ws);
        result = await rollback(
          ws,
          arg(0, 'topic'),
          arg(1, 'step'),
          gh(),
          say,
          yes: flags.contains('--yes'),
        );
      case 'feature-finish':
        await requireTools(ws);
        final finishConfig = AgentctlConfig.load(ws);
        result = await featureFinish(
          ws,
          arg(0, 'topic'),
          gh(),
          say,
          yes: flags.contains('--yes'),
          board: finishConfig == null
              ? null
              : GhBoard(ws.shell, ws.root, finishConfig.board),
        );
      case 'estimates':
        result = estimates(
          ws,
          configured: AgentctlConfig.load(ws)?.stepsPerDay ?? 10,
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
        result = await check(await step());
      case 'goal':
        name = 'goal-${arg(1, 'chain')}-${arg(2, 'goal')}';
        result = await workspaceGate(ws, 'goal', flag('base'));
      case 'chain-gate':
        name = 'chain-gate-${arg(1, 'chain')}';
        result = await workspaceGate(ws, 'chain-gate', flag('base'));
      case 'pin':
        name = 'pin';
        result = await pin(ws, arg(1, 'package'), flag('base'));
      case 'pkg-green':
        name = 'pkg-green';
        result = await pkgGreen(ws, arg(1, 'package'), flag('since'));
      case 'quick':
        result = await quick(ws, flag('since'));
      case 'new-spec':
        topic = arg(0, 'name');
        result = await newSpec(
          ws,
          topic,
          args.length > 1 ? args[1] : null,
          now,
        );
      case 'plan-check':
        result = planCheck(ws, arg(0, 'topic'));
      case 'preflight':
        name = 'preflight-${arg(1, 'chain')}';
        result = await preflight(ws, arg(0, 'topic'), _int(arg(1, 'chain')));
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
        name = '${arg(1, 'step')}-${verify ? 'polish-verify' : 'polish'}';
        result = verify
            ? await polishVerify(await step())
            : await polish(await step());
      case 'commit':
        name = '${arg(1, 'target')}-commit-${arg(2, 'phase')}';
        result = await commitPhase(
          ws,
          arg(0, 'topic'),
          arg(1, 'target'),
          arg(2, 'phase'),
        );
      case 'chain':
        name = 'chain-${arg(1, 'chain')}';
        result = await chainGate(ws, arg(0, 'topic'), arg(1, 'chain'));
      case 'coverage':
        name = 'coverage-${arg(1, 'chain')}';
        result = await coverage(ws, arg(0, 'topic'), arg(1, 'chain'));
      case 'docs-check':
        result = await docsCheck(ws);
      case 'motion-check':
        result = motionCheckGate(ws);
      case 'progress':
        result = await progress(
          ws,
          arg(0, 'topic'),
          now,
          chain: args.length > 1 ? _int(args[1]) : null,
          status: args.length > 2 ? args[2] : null,
        );
      default:
        throw GateError('unknown command "$command"\n$usage');
    }
    final report = ws.exists(Plan.dirOf(topic))
        ? writeReport(ws.root, topic, name, result)
        : null;
    stdout.writeln(jsonEncode(result.toJson(report: report)));
    return result.ok ? 0 : 1;
  } on GateError catch (e) {
    stdout.writeln(
      jsonEncode({'gate': command, 'ok': false, 'error': e.message}),
    );
    return 2;
  }
}

int _int(String s) =>
    int.tryParse(s) ?? (throw GateError('"$s" is not a chain number'));
