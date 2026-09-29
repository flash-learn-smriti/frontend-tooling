/// Deterministic gates for the agent workflow. Every command prints one JSON
/// object and exits 0 (pass), 1 (fail) or 2 (usage / environment error).
library;

import 'dart:convert';
import 'dart:io';

import 'src/commands/chain.dart';
import 'src/commands/commit.dart';
import 'src/commands/coverage.dart';
import 'src/commands/green.dart';
import 'src/commands/plan_check.dart';
import 'src/commands/polish.dart';
import 'src/commands/preflight.dart';
import 'src/commands/red.dart';
import 'src/commands/spec_docs.dart';
import 'src/result.dart';
import 'src/shell.dart';
import 'src/step_context.dart';
import 'src/workspace.dart';

const usage = '''
agentctl <command> [args]

  new-spec <name> [issue]            scaffold specs/<name>/requirements.md
  plan-check <topic>                 validate plan.md + every step's frontmatter
  preflight <topic> <chain>          branch, clean tree, step states for a chain
  red <topic> <step>                 tests compile, planned cases exist, ≥1 fails
  green <topic> <step>               planned tests pass untouched, no stubs, verify ok
  polish <topic> <step> [--verify]   format + fix + analyze (verify: test invariants)
  commit <topic> <step|chain> <red|red-fix|impl|review>
  chain <topic> <chain>              just test + lint + format + coverage
  coverage <topic> <chain|all>       ≥90 % line coverage on changed lib files
  progress <topic> [<chain> <status>] refresh requirements.md Progress block''';

Future<int> run(List<String> argv) async {
  if (argv.isEmpty || argv.first == '-h' || argv.first == '--help') {
    stdout.writeln(usage);
    return argv.isEmpty ? 2 : 0;
  }
  final command = argv.first;
  final args = argv.skip(1).where((a) => !a.startsWith('--')).toList();
  final flags = argv.where((a) => a.startsWith('--')).toSet();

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
    switch (command) {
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
        name = '${arg(1, 'step')}-red';
        result = await red(await step());
      case 'green':
        name = '${arg(1, 'step')}-green';
        result = await green(await step());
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
    final report = ws.exists('specs/$topic')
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
