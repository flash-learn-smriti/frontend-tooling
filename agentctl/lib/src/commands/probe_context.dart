/// `agentctl probe-context`: what a session's starting context is made of, per
/// `--system-prompt` variant (W72). It launches real `claude -p` runs, so a
/// person runs it, never a test; [probeResult] and [probeTable] are pure.
library;

import 'dart:convert';

import '../agents/domain/agent_env.dart';
import '../agents/domain/brief_fragments.dart';
import '../agents/domain/step_brief.dart';
import '../core/failure_bridge.dart';
import '../gates/domain/gate_tooling.dart';
import '../orchestrator/claude.dart';
import '../orchestrator/paths.dart';
import '../orchestrator/roles.dart';
import '../orchestrator/state_file.dart';
import '../plan/domain/spec_text.dart';
import '../result.dart';
import '../spec.dart';
import '../workspace.dart';
import '../workspace/data/io_file_store.dart';
import '../workspace/data/io_process_control.dart';
import '../workspace/data/repositories/config_repository.dart';
import '../workspace/data/system_clock.dart';
import '../workspace/domain/file_store.dart';

/// `append` is today's launch; `replace` swaps Claude Code's system prompt for
/// `_base.md` and the role's; `replace-nosettings` also reads no setting source.
const probeVariants = ['append', 'replace', 'replace-nosettings'];

/// What the probe asks instead of the step's task.
const probePrompt =
    'This is a measurement, not the task: do not use any tool or start the '
    'work. Reply with the first heading of your project instructions '
    '(CLAUDE.md), or with the single word none if you have no project '
    'instructions.';

/// One variant's one-turn run.
class ProbeResult {
  const ProbeResult({
    required this.variant,
    required this.firstContext,
    required this.tools,
    required this.agents,
    required this.skills,
    required this.slashCommands,
    required this.answer,
  });

  final String variant;

  /// Tokens the first API call sent: the floor every turn pays.
  final int firstContext;
  final int tools;
  final int agents;
  final int skills;
  final int slashCommands;

  /// The agent's reply to [probePrompt].
  final String answer;

  /// Whether `CLAUDE.md` reached the session: the agent named a heading.
  bool get instructionsLoaded =>
      answer.trim().isNotEmpty &&
      !RegExp(r'^\W*none\W*$', caseSensitive: false).hasMatch(answer.trim());
}

/// [variant]'s result from the `stream-json` [transcript] lines of its run.
ProbeResult probeResult(String variant, Iterable<String> transcript) {
  final parser = StreamParser(variant);
  transcript.forEach(parser.add);
  return ProbeResult(
    variant: variant,
    firstContext: parser.firstContext,
    tools: parser.initTools.length,
    agents: parser.initAgents.length,
    skills: parser.initSkills.length,
    slashCommands: parser.initSlashCommands.length,
    answer: '${parser.result?['result'] ?? ''}',
  );
}

/// An aligned text table with a row per [results].
String probeTable(List<ProbeResult> results) {
  final rows = [
    [
      'variant',
      'first context',
      'tools',
      'agents',
      'skills',
      'slash',
      'CLAUDE.md',
    ],
    for (final r in results)
      [
        r.variant,
        '${r.firstContext}',
        '${r.tools}',
        '${r.agents}',
        '${r.skills}',
        '${r.slashCommands}',
        r.instructionsLoaded ? 'yes' : 'no',
      ],
  ];
  final widths = [
    for (var i = 0; i < rows.first.length; i++)
      rows.map((r) => r[i].length).reduce((a, b) => a > b ? a : b),
  ];
  return [
    for (final r in rows)
      [for (var i = 0; i < r.length; i++) r[i].padRight(widths[i])]
          .join('  ')
          .trimRight(),
  ].join('\n');
}

/// Launches one real one-turn `claude -p` per [probeVariants] for [stepId]'s
/// brief as [roleName]'s agent would get it, and returns the table. The runs
/// use a scratch state dir, so a chain run on [topic] is left alone.
Future<String> probeContext(
  Workspace ws, {
  required AgentRunner Function({
    required String worktree,
    required Map<String, String> baseEnv,
    required String Function(String session) transcriptPath,
    void Function(String line)? log,
  })
  runnerFor,
  required String topic,
  required String stepId,
  String roleName = 'implementer',
  String model = 'haiku',
  FileStore files = const IoFileStore(),
}) async {
  final agentRole =
      roles[roleName] ?? (throw GateError('unknown role $roleName'));
  final plan = Plan.load(ws, topic);
  final step = plan.step(stepId);
  final sdk = await resolveFlutterSdk(ws.shell);
  final state = files.createTemp('agentctl_probe_').orThrow();
  final paths = StatePaths(state, files: files)..ensure();
  try {
    await snapshotTooling(ws, paths);
    writeSettings(
      paths,
      await sandboxLayout(
        ws,
        sdk,
        control: const IoProcessControl(SystemClock()),
      ),
      files: files,
    );
    final context = stepContext(
      ws,
      plan,
      step,
      agentRole,
      budgets: ConfigRepository(
        ws.abs('tool/agentctl/config.yaml'),
        files: ws.files,
      ).budgets().orThrow(),
    );
    final brief = sections([
      ('', 'You are the **${agentRole.name}** for step $stepId of **$topic**.'),
      (
        'Ground rules',
        groundRules(worktree: ws.root, writes: agentRole.writes),
      ),
      ('', context.text),
    ]);
    final base = ws.read(basePromptFile);
    final prompt = ws.read(agentRole.promptFile);
    final session = [for (final v in probeVariants) (v, uuid())];
    final common = {
      'AGENT_TOPIC': topic,
      'AGENT_CHAIN': '00',
      'AGENT_WT': ws.root,
      'AGENT_STATE_DIR': paths.dir,
      'AGENT_SDK': sdk,
      'AGENT_BIN': paths.agentctlBin,
      'AGENT_BIN_DIR': paths.binDir,
      'AGENT_TOOLING': paths.toolingDir,
    };
    final runner = runnerFor(
      worktree: ws.root,
      baseEnv: agentBaseEnv(sdk, common),
      transcriptPath: paths.log,
    );
    final results = <ProbeResult>[];
    for (final (variant, id) in session) {
      paths.writeBrief(id, brief, context.inlined);
      final replace = variant != 'append';
      await runner
          .run(
            AgentSpec(
              role: agentRole.name,
              model: model,
              effort: 'low',
              maxTurns: 1,
              sessionId: id,
              prompt: '$brief\n\n---\n$probePrompt',
              systemPrompt: replace ? '$base\n\n$prompt' : prompt,
              replaceSystemPrompt: replace,
              settingSources: variant == 'replace-nosettings' ? '' : 'project',
              settingsFile: paths.settings(agentRole.name),
              tools: agentRole.tools,
              env: {
                'AGENT_ROLE': agentRole.name,
                'AGENT_PHASE': 'probe',
                'AGENT_STEP': stepId,
                'AGENT_KEY': '$stepId/probe',
                'AGENT_PACKAGES': '',
                'AGENT_CONTEXT_FILE': paths.brief(id),
                'AGENT_INLINED_FILE': paths.inlined(id),
              },
            ),
          )
          .orThrow();
      results.add(
        probeResult(
          variant,
          const LineSplitter().convert(files.read(paths.log(id)).orThrow()),
        ),
      );
    }
    return probeTable(results);
  } finally {
    files.delete(state, recursive: true);
  }
}
