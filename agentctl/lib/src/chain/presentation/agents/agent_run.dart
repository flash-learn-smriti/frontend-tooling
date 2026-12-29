import 'dart:math' hide log;

import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/chain/domain/agent_ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/state_file.dart';

// quality-ignore: dependency-fan-out — AgentRunEnv is a wiring bag handed from AgentLauncher to each AgentRun, so its nine fields are the collaborators one agent run needs

const Set<String> reviewRoles = <String>{
  'spec-reviewer',
  'quality-reviewer',
  'skeptic',
};

const int _timeoutRetries = 2;

AgentSpec freshAgentSession(AgentSpec spec, String why) => spec.copyWith(
  sessionId: uuid(),
  prompt:
      'An earlier session at this task was stopped $why; whatever it '
      'changed is still in the worktree (`git status`, `git diff`). Pick up '
      'from there.\n\n${spec.prompt}',
);

class AgentRunEnv {
  const AgentRunEnv({
    required this.budgets,
    required this.budgetGuard,
    required this.status,
    required this.tag,
    required this.ledger,
    required this.runner,
    required this.support,
    required this.clock,
    required this.log,
    required this.save,
  });

  final Budgets budgets;
  final BudgetGuard budgetGuard;
  final StatusFile status;
  final String tag;
  final Ledger ledger;
  final AgentRunner runner;
  final RunSupport support;
  final Clock clock;
  final Log log;
  final void Function(
    AgentSpec spec, {
    required String key,
    required int rung,
    required int attempt,
    String? role,
  })
  save;
}

class AgentRun {
  AgentRun(
    this.env,
    this.launch, {
    required this.key,
    required this.rung,
    required this.attempt,
  }) : current = launch,
       worked = launch.resume;

  final AgentRunEnv env;
  final AgentSpec launch;
  final String key;
  final int rung;
  final int attempt;
  AgentSpec current;
  bool worked;
  int transientRetries = 0;
  int timeouts = 0;

  bool get review => reviewRoles.contains(launch.role);
  int get cap => review ? env.budgets.reviewTokens : env.budgets.phaseTokens;
  String get capName => review ? 'review' : 'phase';
  String get step => launch.env['AGENT_STEP'] ?? key;

  Future<AgentOutcome> run() async {
    env.budgetGuard.checkBudget(key);
    env.save(launch, key: key, rung: rung, attempt: attempt);
    while (true) {
      final AgentOutcome? o = await _turn();
      if (o != null) {
        return o;
      }
    }
  }

  Halt _spentError() => env.budgetGuard.tooBig(
    key,
    step,
    'its runs spent the $cap-token $capName budget',
  );

  void _recordOrThrowCap(AgentOutcome o, bool phaseCapped) {
    if (phaseCapped && o.subtype == 'budget_exceeded') {
      throw _spentError();
    }
    if (o.subtype == 'timeout') {
      env.ledger.record(
        LedgerRow.watchdog(
          key: key,
          role: launch.role,
          limit: o.watchdog ?? '',
          session: o.sessionId,
        ),
      );
    }
  }

  Future<AgentOutcome?> _turn() async {
    final int left = cap - env.budgetGuard.spent(key);
    if (left <= 0) {
      throw _spentError();
    }
    final int fullLimit = launch.tokenLimit ?? env.budgets.runTokens;
    final bool phaseCapped = left < fullLimit;
    current = current.copyWith(
      resume: current.resume,
      tokenLimit: min(fullLimit, left),
    );
    env.status.update(
      chain: env.tag,
      key: key,
      role: launch.role,
      model: launch.model,
      state: 'agent',
    );
    final String launchId = uuid();
    env.ledger.record(
      LedgerRow.launch(
        key: key,
        role: launch.role,
        rung: rung,
        attempt: attempt,
        model: launch.model,
        effort: launch.effort,
        session: current.sessionId,
        launch: launchId,
      ),
    );
    final AgentOutcome o = await env.runner.run(current).orThrow();
    env.ledger.record(
      agentLedgerRow(
        launch,
        o,
        LedgerAttempt(
          launchId: launchId,
          key: key,
          rung: rung,
          attempt: attempt,
        ),
      ),
    );
    _recordOrThrowCap(o, phaseCapped);
    await env.support.requireProtected(key, step: step);
    env.log(
      '    ${o.subtype} · ${o.turns} turns · ${o.usage.total} tokens · '
      'context ${o.firstContext} → ${o.peakContext}'
      '${o.status == null ? '' : ' · ${o.status}'}',
    );
    if (o.subtype == 'tool_leak') {
      throw _toolLeakHalt();
    }
    if (await _sleepThroughUsageLimit(o)) {
      return null;
    }
    if (_retryAfterTimeout(o)) {
      return null;
    }
    if (o.calls > 0) {
      worked = true;
    }
    if (await _retryTransient(o)) {
      return null;
    }
    return o;
  }

  Halt _toolLeakHalt() => Halt(
    key,
    'the agent session loaded MCP tools despite --strict-mcp-config',
    details:
        'MCP schemas are re-sent on every turn and MCP servers run '
        'outside the sandbox (W19). Find what still loads them: '
        '`.mcp.json`, claude.ai connectors, a plugin.',
    step: step,
  );

  Future<bool> _sleepThroughUsageLimit(AgentOutcome o) async {
    final DateTime? limited = o.rateLimitedUntil;
    final bool limitText = RegExp(
      'hit your .*limit|usage limit',
      caseSensitive: false,
    ).hasMatch(o.text);
    final bool limitHit = limited != null || limitText;
    final bool failed = o.isError || o.subtype == 'crash';
    if (!limitHit || !failed) {
      return false;
    }
    final DateTime until =
        limited ?? env.clock.now().add(const Duration(minutes: 15));
    Duration wait =
        until.difference(env.clock.now()) + const Duration(seconds: 90);
    if (wait < const Duration(minutes: 1)) {
      wait = const Duration(minutes: 1);
    }
    env.log(
      '  ⏸ usage limit — sleeping until ${env.clock.now().add(wait).toLocal()}',
    );
    env.ledger.record(LedgerRow.sleep(key: key, seconds: wait.inSeconds));
    await env.support.sleep(wait, key: key);
    current = current.resume
        ? current.resumed(
            'You were paused by a usage limit. Continue exactly where you '
            'left off.',
          )
        : freshAgentSession(launch, 'by a usage limit');
    env.save(
      current,
      key: key,
      rung: rung,
      attempt: attempt,
      role: launch.role,
    );
    return true;
  }

  bool _retryAfterTimeout(AgentOutcome o) {
    if (o.subtype != 'timeout' || timeouts >= _timeoutRetries) {
      return false;
    }
    timeouts++;
    env.log(
      '  ↻ the agent timed out (${o.watchdog ?? 'watchdog'}) — starting a '
      'fresh session',
    );
    current = freshAgentSession(
      launch,
      'by the watchdog (it ${o.watchdog == 'max' ? 'ran too long' : 'went quiet'})',
    );
    env.save(current, key: key, rung: rung, attempt: attempt);
    return true;
  }

  Future<bool> _retryTransient(AgentOutcome o) async {
    final bool transient = o.transient || o.subtype == 'crash';
    if (!transient || transientRetries >= 4) {
      return false;
    }
    transientRetries++;
    final Duration wait = Duration(
      seconds: 30 * transientRetries * transientRetries,
    );
    env.log(
      '  ↻ ${o.apiErrorStatus ?? o.subtype} — retrying in ${wait.inSeconds}s',
    );
    await env.support.sleep(wait, key: key);
    final bool fresh = o.calls == 0 && !worked;
    current = fresh
        ? launch.copyWith(sessionId: uuid())
        : current.resumed(
            'The previous request failed. Continue exactly where you left '
            'off.',
          );
    if (fresh) {
      env.save(current, key: key, rung: rung, attempt: attempt);
    }
    return true;
  }
}
