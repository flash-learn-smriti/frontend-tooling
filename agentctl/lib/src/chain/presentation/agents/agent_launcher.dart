import 'dart:math' hide log;

import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

const Set<String> _reviewRoles = <String>{
  'spec-reviewer',
  'quality-reviewer',
  'skeptic',
};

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
    final AgentSpec launch = this.spec(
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
    final AgentSpec spec = interrupted && !resume
        ? freshSession(launch, 'when the previous run ended')
        : launch;
    AgentOutcome o = await runAgent(spec, key: key, rung: 0, attempt: 1);
    final bool reviewer = _reviewRoles.contains(role.name);
    if (reviewer && o.subtype == 'budget_exceeded') {
      o = await runAgent(
        freshSession(launch, 'after the run limit'),
        key: key,
        rung: 1,
        attempt: 1,
      );
      if (o.subtype == 'budget_exceeded') {
        InProgress.clear(paths.inProgress, files: ws.files);
        throw budgetGuard.tooBig(
          key,
          key,
          'its ${role.name} runs hit the ${budgets.runTokens}-token run limit '
          'twice',
        );
      }
    }
    InProgress.clear(paths.inProgress, files: ws.files);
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
  }) async {
    final AgentSpec spec = launch;
    final bool review = _reviewRoles.contains(spec.role);
    final int cap = review ? budgets.reviewTokens : budgets.phaseTokens;
    final String capName = review ? 'review' : 'phase';
    budgetGuard.checkBudget(key);
    saveInProgress(spec, key: key, rung: rung, attempt: attempt);
    AgentSpec current = spec;
    int transientRetries = 0;
    int timeouts = 0;
    bool worked = spec.resume;
    while (true) {
      final int left = cap - budgetGuard.spent(key);
      if (left <= 0) {
        throw budgetGuard.tooBig(
          key,
          spec.env['AGENT_STEP'] ?? key,
          'its runs spent the $cap-token $capName budget',
        );
      }
      final int fullLimit = spec.tokenLimit ?? budgets.runTokens;
      final bool phaseCapped = left < fullLimit;
      current = current.copyWith(
        resume: current.resume,
        tokenLimit: min(fullLimit, left),
      );
      status.update(
        chain: tag,
        key: key,
        role: spec.role,
        model: spec.model,
        state: 'agent',
      );
      final String launchId = uuid();
      ledger.record(
        LedgerRow.launch(
          key: key,
          role: spec.role,
          rung: rung,
          attempt: attempt,
          model: spec.model,
          effort: spec.effort,
          session: current.sessionId,
          launch: launchId,
        ),
      );
      final AgentOutcome o = await runner.run(current).orThrow();
      ledger.record(
        LedgerRow.agent(
          launch: launchId,
          key: key,
          role: spec.role,
          rung: rung,
          attempt: attempt,
          model: spec.model,
          effort: spec.effort,
          session: o.sessionId,
          subtype: o.subtype,
          status: o.status,
          turns: o.turns,
          durationMs: o.durationMs,
          usage: o.usage,
          costUsd: o.costUsd,
          calls: o.calls,
          firstContext: o.firstContext,
          peakContext: o.peakContext,
          tools: o.tools,
          denials: o.denials.take(10).toList(),
        ),
      );
      if (phaseCapped && o.subtype == 'budget_exceeded') {
        throw budgetGuard.tooBig(
          key,
          spec.env['AGENT_STEP'] ?? key,
          'its runs spent the $cap-token $capName budget',
        );
      }
      if (o.subtype == 'timeout') {
        ledger.record(
          LedgerRow.watchdog(
            key: key,
            role: spec.role,
            limit: o.watchdog ?? '',
            session: o.sessionId,
          ),
        );
      }
      await support.requireProtected(key, step: spec.env['AGENT_STEP'] ?? key);
      log(
        '    ${o.subtype} · ${o.turns} turns · ${o.usage.total} tokens · '
        'context ${o.firstContext} → ${o.peakContext}'
        '${o.status == null ? '' : ' · ${o.status}'}',
      );
      if (o.subtype == 'tool_leak') {
        throw Halt(
          key,
          'the agent session loaded MCP tools despite --strict-mcp-config',
          details:
              'MCP schemas are re-sent on every turn and MCP servers run '
              'outside the sandbox (W19). Find what still loads them: '
              '`.mcp.json`, claude.ai connectors, a plugin.',
          step: spec.env['AGENT_STEP'] ?? key,
        );
      }
      final DateTime? limited = o.rateLimitedUntil;
      final bool limitText = RegExp(
        'hit your .*limit|usage limit',
        caseSensitive: false,
      ).hasMatch(o.text);
      if ((limited != null || limitText) &&
          (o.isError || o.subtype == 'crash')) {
        final DateTime until =
            limited ?? clock.now().add(const Duration(minutes: 15));
        Duration wait =
            until.difference(clock.now()) + const Duration(seconds: 90);
        if (wait < const Duration(minutes: 1)) {
          wait = const Duration(minutes: 1);
        }
        log(
          '  ⏸ usage limit — sleeping until ${clock.now().add(wait).toLocal()}',
        );
        ledger.record(LedgerRow.sleep(key: key, seconds: wait.inSeconds));
        await support.sleep(wait, key: key);
        current = current.resume
            ? current.resumed(
                'You were paused by a usage limit. Continue exactly where you '
                'left off.',
              )
            : freshSession(spec, 'by a usage limit');
        saveInProgress(
          current,
          key: key,
          rung: rung,
          attempt: attempt,
          role: spec.role,
        );
        continue;
      }
      // ponytail: A hung session resumed hangs again, so the timeout retry
      // starts a fresh session at once.
      if (o.subtype == 'timeout' && timeouts < _timeoutRetries) {
        timeouts++;
        log(
          '  ↻ the agent timed out (${o.watchdog ?? 'watchdog'}) — starting a '
          'fresh session',
        );
        current = freshSession(
          spec,
          'by the watchdog (it ${o.watchdog == 'max' ? 'ran too long' : 'went quiet'})',
        );
        saveInProgress(current, key: key, rung: rung, attempt: attempt);
        continue;
      }
      if (o.calls > 0) {
        worked = true;
      }
      if ((o.transient || o.subtype == 'crash') && transientRetries < 4) {
        transientRetries++;
        final Duration wait = Duration(
          seconds: 30 * transientRetries * transientRetries,
        );
        log(
          '  ↻ ${o.apiErrorStatus ?? o.subtype} — retrying in ${wait.inSeconds}s',
        );
        await support.sleep(wait, key: key);
        current = o.calls == 0 && !worked
            ? spec.copyWith(sessionId: uuid())
            : current.resumed(
                'The previous request failed. Continue exactly where you left '
                'off.',
              );
        if (o.calls == 0 && !worked) {
          saveInProgress(current, key: key, rung: rung, attempt: attempt);
        }
        continue;
      }
      return o;
    }
  }

  bool warm(InProgress record) {
    final DateTime? at = record.savedAt;
    return at != null && clock.now().difference(at) <= budgets.resumeWithin;
  }

  static const int _timeoutRetries = 2;

  AgentSpec freshSession(AgentSpec spec, String why) => spec.copyWith(
    sessionId: uuid(),
    prompt:
        'An earlier session at this task was stopped $why; whatever it '
        'changed is still in the worktree (`git status`, `git diff`). Pick up '
        'from there.\n\n${spec.prompt}',
  );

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
