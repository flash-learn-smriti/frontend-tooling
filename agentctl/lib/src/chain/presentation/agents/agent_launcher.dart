import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_run.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — AgentLauncher is the single agent entry point and needs the ledger, runner, status file, clock, support and budget guard to launch an agent
// quality-ignore: parameter-count — the AgentSpec builder turns a role, a rung and independent run identifiers into one AgentSpec, and callers pass each separately

@LazySingleton(scope: 'run')
class AgentLauncher with RunAccess {
  AgentLauncher({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.ledger,
    required this.runner,
    required this.status,
    required this.clock,
    required this.support,
    required this.budgetGuard,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final Ledger ledger;
  final AgentRunner runner;
  final StatusFile status;
  final Clock clock;
  final RunSupport support;
  final BudgetGuard budgetGuard;

  AgentSpec spec(
    Role role,
    Rung rung,
    String key,
    String phase,
    String step,
    String session,
    String packages,
    String prompt, {
    bool resume = false,
  }) => AgentSpec(
    role: role.name,
    model: role.model ?? rung.model,
    effort: role.effort ?? rung.effort,
    maxTurns: role.onLadder ? budgets.maxTurns : role.maxTurns,
    tokenLimit: budgets.runTokens,
    sessionId: session,
    prompt: prompt,
    systemPrompt: budgets.systemPrompt == 'replace'
        ? '${support.readAgentctl(basePromptFile)}\n\n'
              '${support.readAgentctl(role.promptFile)}'
        : support.readAgentctl(role.promptFile),
    replaceSystemPrompt: budgets.systemPrompt == 'replace',
    settingsFile: paths.settings(role.name),
    schema: role.schema,
    tools: role.tools,
    resume: resume,
    env: <String, String>{
      'AGENT_ROLE': role.name,
      'AGENT_PHASE': phase,
      'AGENT_STEP': step,
      'AGENT_TDD': ?chain.steps
          .where((Step s) => s.id == step)
          .firstOrNull
          ?.tdd,
      'AGENT_KEY': key,
      'AGENT_PACKAGES': packages,
      'AGENT_CONTEXT_FILE': paths.brief(session),
      'AGENT_INLINED_FILE': paths.inlined(session),
    },
  );

  Future<AgentOutcome> runFixed({
    required String key,
    required Role role,
    required String brief,
    List<String> inlined = const <String>[],
    bool overrunOk = false,
  }) async {
    final InProgress? record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: clock,
    );
    final bool interrupted =
        record != null && record.key == key && record.role == role.name;
    final bool resume = interrupted && warm(record);
    final String session = resume ? record.session : uuid();
    if (!resume) {
      paths.writeBrief(session, brief, inlined);
    }
    log('  $key: ${role.name} (${role.model} ${role.effort})');
    final AgentSpec launch = _fixedSpec(role, key, session, brief, resume);
    final AgentSpec spec = interrupted && !resume
        ? freshSession(launch, 'when the previous run ended')
        : launch;
    final AgentOutcome first = await runAgent(
      spec,
      key: key,
      rung: 0,
      attempt: 1,
    );
    final AgentOutcome o = await _reviewerOverrunRetry(
      role,
      key,
      launch,
      first,
    );
    InProgress.clear(paths.inProgress, files: ws.files);
    return _requireStructured(o, role, key, overrunOk);
  }

  AgentSpec _fixedSpec(
    Role role,
    String key,
    String session,
    String brief,
    bool resume,
  ) => spec(
    role,
    ladderConfig.rungs.first,
    key,
    role.name,
    key,
    session,
    '',
    resume
        ? 'You were interrupted. Continue your task exactly where you left off.'
        : '$brief\n\n---\nWhen you are done, return your structured result.',
    resume: resume,
  );

  Future<AgentOutcome> _reviewerOverrunRetry(
    Role role,
    String key,
    AgentSpec launch,
    AgentOutcome first,
  ) async {
    if (!reviewRoles.contains(role.name) ||
        first.subtype != 'budget_exceeded') {
      return first;
    }
    final AgentOutcome o = await runAgent(
      freshSession(launch, 'after the run limit'),
      key: key,
      rung: 1,
      attempt: 1,
    );
    if (o.subtype != 'budget_exceeded') {
      return o;
    }
    InProgress.clear(paths.inProgress, files: ws.files);
    throw budgetGuard.tooBig(
      key,
      key,
      'its ${role.name} runs hit the ${budgets.runTokens}-token run limit '
      'twice',
    );
  }

  AgentOutcome _requireStructured(
    AgentOutcome o,
    Role role,
    String key,
    bool overrunOk,
  ) {
    final bool overrun = overrunOk && o.subtype == 'budget_exceeded';
    if (o.structured == null && !overrun) {
      throw Halt(
        key,
        '${role.name} returned no structured result (${o.subtype})',
        details: tail(o.text, 20),
        step: key,
      );
    }
    return o;
  }

  Future<AgentOutcome> runAgent(
    AgentSpec launch, {
    required String key,
    required int rung,
    required int attempt,
  }) =>
      AgentRun(_runEnv(), launch, key: key, rung: rung, attempt: attempt).run();

  AgentRunEnv _runEnv() => AgentRunEnv(
    budgets: budgets,
    budgetGuard: budgetGuard,
    status: status,
    tag: tag,
    ledger: ledger,
    runner: runner,
    support: support,
    clock: clock,
    log: log,
    save: saveInProgress,
  );

  bool warm(InProgress record) {
    final DateTime? at = record.savedAt;
    return at != null && clock.now().difference(at) <= budgets.resumeWithin;
  }

  AgentSpec freshSession(AgentSpec spec, String why) =>
      freshAgentSession(spec, why);

  void saveInProgress(
    AgentSpec spec, {
    required String key,
    required int rung,
    required int attempt,
    String? role,
  }) {
    currentKey = key;
    InProgress(
      chain: tag,
      key: key,
      role: role ?? spec.role,
      rung: rung < 1 ? 1 : rung,
      attempt: attempt,
      session: spec.sessionId,
      model: spec.model,
      effort: spec.effort,
      savedAt: clock.now(),
    ).save(paths.inProgress, files: ws.files);
  }
}
