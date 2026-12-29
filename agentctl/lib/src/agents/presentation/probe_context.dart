library;

import 'dart:convert';

import 'package:agentctl/src/agents/domain/agent_env.dart';
import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/agents/domain/stream_parser.dart';
import 'package:agentctl/src/chain/domain/run_env.dart' show hostEnv;
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/gate_tooling.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/process_control.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

// quality-ignore: parameter-count — probeContext is the single entry point of the probe command, and it takes the collaborators and role options from that command by name.

const List<String> probeVariants = <String>[
  'append',
  'replace',
  'replace-nosettings',
];

const String probePrompt =
    'This is a measurement, not the task: do not use any tool or start the '
    'work. Reply with the first heading of your project instructions '
    '(CLAUDE.md), or with the single word none if you have no project '
    'instructions.';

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

  final int firstContext;
  final int tools;
  final int agents;
  final int skills;
  final int slashCommands;

  final String answer;

  bool get instructionsLoaded =>
      answer.trim().isNotEmpty &&
      !RegExp(r'^\W*none\W*$', caseSensitive: false).hasMatch(answer.trim());
}

ProbeResult probeResult(String variant, Iterable<String> transcript) {
  final StreamParser parser = StreamParser(variant);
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

String probeTable(List<ProbeResult> results) {
  final List<List<String>> rows = <List<String>>[
    <String>[
      'variant',
      'first context',
      'tools',
      'agents',
      'skills',
      'slash',
      'CLAUDE.md',
    ],
    for (final ProbeResult r in results)
      <String>[
        r.variant,
        '${r.firstContext}',
        '${r.tools}',
        '${r.agents}',
        '${r.skills}',
        '${r.slashCommands}',
        if (r.instructionsLoaded) 'yes' else 'no',
      ],
  ];
  final List<int> widths = <int>[
    for (int i = 0; i < rows.first.length; i++)
      rows
          .map((List<String> r) => r[i].length)
          .reduce((int a, int b) => a > b ? a : b),
  ];
  return <String>[
    for (final List<String> r in rows)
      <String>[for (int i = 0; i < r.length; i++) r[i].padRight(widths[i])]
          .join('  ')
          .trimRight(),
  ].join('\n');
}

Future<String> probeContext(
  Workspace ws, {
  required AgentRunnerFor runnerFor,
  required HostEnvironment host,
  required GitRepositoryInterface git,
  required String topic,
  required String stepId,
  required FileStore files,
  required ProcessControl control,
  required ConfigRepositoryInterface config,
  String roleName = 'implementer',
  String model = 'haiku',
}) async {
  final Role agentRole =
      roles[roleName] ?? (throw GateError('unknown role $roleName'));
  final Plan plan = Plan.load(ws, topic);
  final Step step = plan.step(stepId);
  final String sdk = await resolveHostSdk(ws.shell, files: files, host: host);
  final String state = files.createTemp('agentctl_probe_').orThrow();
  final StatePaths paths = StatePaths(state, files: files)..ensure();
  try {
    await snapshotTooling(ws, paths);
    writeSettings(
      paths,
      await sandboxLayout(ws, sdk, control: control, host: host, git: git),
      files: files,
    );
    final StepBrief context = stepContext(
      ws,
      plan,
      step,
      agentRole,
      budgets: config.budgets().orThrow(),
    );
    final String brief = _probeBrief(
      worktree: ws.root,
      topic: topic,
      stepId: stepId,
      agentRole: agentRole,
      contextText: context.text,
    );
    final _ProbeRequest request = _ProbeRequest(
      role: agentRole,
      model: model,
      stepId: stepId,
      brief: brief,
      systemBase: ws.read(basePromptFile),
      rolePrompt: ws.read(agentRole.promptFile),
      inlined: context.inlined,
    );
    final List<(String, String)> session = _newSession();
    final AgentRunner runner = runnerFor(
      worktree: ws.root,
      baseEnv: agentBaseEnv(sdk, _probeEnv(ws, topic, sdk, paths), host: host),
      transcriptPath: paths.log,
    );
    final List<(String, List<String>)> transcripts = await _runVariants(
      runner: runner,
      request: request,
      paths: paths,
      files: files,
      session: session,
    );
    return probeTable(<ProbeResult>[
      for (final (String variant, List<String> lines) in transcripts)
        probeResult(variant, lines),
    ]);
  } finally {
    files.delete(state, recursive: true);
  }
}

List<(String, String)> _newSession() => <(String, String)>[
  for (final String v in probeVariants) (v, uuid()),
];

Future<List<(String, List<String>)>> _runVariants({
  required AgentRunner runner,
  required _ProbeRequest request,
  required StatePaths paths,
  required FileStore files,
  required List<(String, String)> session,
}) async {
  final List<(String, List<String>)> transcripts = <(String, List<String>)>[];
  for (final (String variant, String id) in session) {
    paths.writeBrief(id, request.brief, request.inlined);
    await runner.run(_probeSpec(request, paths, variant, id)).orThrow();
    transcripts.add((
      variant,
      const LineSplitter().convert(files.read(paths.log(id)).orThrow()),
    ));
  }
  return transcripts;
}

String _probeBrief({
  required String worktree,
  required String topic,
  required String stepId,
  required Role agentRole,
  required String contextText,
}) => sections(<(String, String)>[
  ('', 'You are the **${agentRole.name}** for step $stepId of **$topic**.'),
  ('Ground rules', groundRules(worktree: worktree, writes: agentRole.writes)),
  ('', contextText),
]);

Map<String, String> _probeEnv(
  Workspace ws,
  String topic,
  String sdk,
  StatePaths paths,
) => <String, String>{
  'AGENT_TOPIC': topic,
  'AGENT_CHAIN': '00',
  'AGENT_WT': ws.root,
  'AGENT_STATE_DIR': paths.dir,
  'AGENT_SDK': sdk,
  'AGENT_BIN': paths.agentctlBin,
  'AGENT_BIN_DIR': paths.binDir,
  'AGENT_TOOLING': paths.toolingDir,
  ...hostEnv(ws.root),
};

class _ProbeRequest {
  const _ProbeRequest({
    required this.role,
    required this.model,
    required this.stepId,
    required this.brief,
    required this.systemBase,
    required this.rolePrompt,
    required this.inlined,
  });

  final Role role;
  final String model;
  final String stepId;
  final String brief;
  final String systemBase;
  final String rolePrompt;
  final List<String> inlined;
}

AgentSpec _probeSpec(
  _ProbeRequest request,
  StatePaths paths,
  String variant,
  String id,
) {
  final bool replace = variant != 'append';
  return AgentSpec(
    role: request.role.name,
    model: request.model,
    effort: 'low',
    maxTurns: 1,
    sessionId: id,
    prompt: '${request.brief}\n\n---\n$probePrompt',
    systemPrompt: replace
        ? '${request.systemBase}\n\n${request.rolePrompt}'
        : request.rolePrompt,
    replaceSystemPrompt: replace,
    settingSources: variant == 'replace-nosettings' ? '' : 'project',
    settingsFile: paths.settings(request.role.name),
    tools: request.role.tools,
    env: <String, String>{
      'AGENT_ROLE': request.role.name,
      'AGENT_PHASE': 'probe',
      'AGENT_STEP': request.stepId,
      'AGENT_KEY': '${request.stepId}/probe',
      'AGENT_PACKAGES': '',
      'AGENT_CONTEXT_FILE': paths.brief(id),
      'AGENT_INLINED_FILE': paths.inlined(id),
    },
  );
}
