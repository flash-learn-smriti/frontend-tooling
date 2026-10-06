import 'dart:io' show PathNotFoundException;

import 'package:yaml/yaml.dart';

import 'orchestrator/roles.dart' as defs;
import 'result.dart';
import 'workspace.dart';

enum BoardStatus { backlog, draft, ready, inProgress, inReview, done }

const _configPath = 'tool/agentctl/config.yaml';

/// Reads a repository-relative file: a run under self hosting passes the
/// trusted root's, so no loader sees a `config.yaml` an agent wrote.
typedef ConfigReader = String Function(String rel);

/// The text of `config.yaml`, from [read] or the worktree; null when absent.
String? _configText(Workspace ws, ConfigReader? read) {
  if (read == null) return ws.exists(_configPath) ? ws.read(_configPath) : null;
  try {
    return read(_configPath);
  } on PathNotFoundException {
    return null;
  }
}

const _statusKeys = {
  'backlog': BoardStatus.backlog,
  'draft': BoardStatus.draft,
  'ready': BoardStatus.ready,
  'in_progress': BoardStatus.inProgress,
  'in_review': BoardStatus.inReview,
  'done': BoardStatus.done,
};

const _fieldKeys = [
  'status',
  'priority',
  'size',
  'estimate',
  'start',
  'target',
];

/// The Smriti GitHub Projects board: where it is and what its fields and
/// Status options are called.
class BoardConfig {
  const BoardConfig({
    required this.owner,
    required this.number,
    required this.fields,
    required this.statuses,
  });

  final String owner;
  final int number;

  /// `status`, `priority`, `size`, `estimate`, `start`, `target` → field name.
  final Map<String, String> fields;

  /// Status → its option name on the board.
  final Map<BoardStatus, String> statuses;
}

class AgentctlConfig {
  const AgentctlConfig({required this.board, required this.stepsPerDay});

  final BoardConfig board;
  final int stepsPerDay;

  /// Null when `tool/agentctl/config.yaml` is absent (no board writes then).
  static AgentctlConfig? load(Workspace ws, {ConfigReader? read}) {
    final text = _configText(ws, read);
    if (text == null) return null;
    final root = loadYaml(text);

    Object? at(String dotted) {
      Object? node = root;
      for (final key in dotted.split('.')) {
        node = node is YamlMap ? node[key] : null;
      }
      if (node == null) throw GateError('$_configPath: missing $dotted');
      return node;
    }

    return AgentctlConfig(
      board: BoardConfig(
        owner: '${at('board.owner')}',
        number: at('board.number') as int,
        fields: {for (final k in _fieldKeys) k: '${at('board.fields.$k')}'},
        statuses: {
          for (final e in _statusKeys.entries)
            e.value: '${at('board.statuses.${e.key}')}',
        },
      ),
      stepsPerDay: at('steps_per_day') as int,
    );
  }
}

/// Hard per-run limits (`budgets:` in `tool/agentctl/config.yaml`; every key
/// optional). The orchestrator kills a run that passes [runTokens] and stops a
/// phase whose runs together spent [phaseTokens].
class Budgets {
  const Budgets({
    this.runTokens = 500000,
    this.phaseTokens = 1500000,
    this.maxTurns = 30,
    this.attemptsPerRung = 2,
    this.overruns = 2,
    this.disputesPerStep = 2,
    this.briefTokens = 15000,
    this.systemPrompt = 'append',
    this.agentIdleMinutes = 15,
    this.agentMaxMinutes = 45,
    this.stepGateMinutes = 15,
    this.workspaceGateMinutes = 45,
    this.infraRetryMinutes = 30,
    this.resumeWithinMinutes = 5,
    this.lessonsMax = 8,
    this.stuckAfter = 3,
    this.skepticBatch = 8,
    this.reviewMaxRung = 2,
  });

  /// Tokens one `claude -p` launch may process, cache reads included (W40).
  final int runTokens;

  /// Tokens every launch of one unit of work (`01-03/green`) may process.
  final int phaseTokens;

  /// `--max-turns` of every ladder rung.
  final int maxTurns;

  /// Fresh sessions per rung before the ladder climbs.
  final int attemptsPerRung;

  /// Runs over [runTokens] in one phase before it halts as a step too big.
  final int overruns;

  /// Test disputes one step may have arbitrated; the next one halts.
  final int disputesPerStep;

  /// The largest implementer brief `plan-check` accepts for a format-2 step:
  /// it is the floor of every turn's context.
  final int briefTokens;

  /// `append`: role prompts go after Claude Code's own system prompt.
  /// `replace`: they go after `prompts/_base.md` instead, a far shorter one.
  final String systemPrompt;

  /// Watchdog: an agent whose stream is silent this long is killed. Keep it
  /// above 10: a package's test run inside an agent's Bash is silent for minutes.
  final int agentIdleMinutes;

  /// Watchdog: wall clock of one agent launch.
  final int agentMaxMinutes;

  /// Watchdog of the per-step gates (`red`, `green`, `snap`, `polish`,
  /// `check`, `quick`, `t`), and of any gate not named below.
  final int stepGateMinutes;

  /// Watchdog of the workspace gates ([workspaceGates]).
  final int workspaceGateMinutes;

  /// How long a `gh`, `git fetch`, `git push` or `flutter pub get` that
  /// fails like a network outage is retried before the run halts.
  final int infraRetryMinutes;

  /// An interrupted agent session is resumed only if it showed life this
  /// recently: past it the prompt cache is cold, and a resume would pay for
  /// the whole conversation again (W52).
  final int resumeWithinMinutes;

  /// Lessons one brief carries: the newest that match its tags.
  final int lessonsMax;

  /// Failures of one phase with the same fingerprint before it halts as
  /// stuck instead of climbing on.
  final int stuckAfter;

  /// Findings of one reviewer run one skeptic rules on; a larger run is split
  /// in order.
  final int skepticBatch;

  /// The last ladder rung a review fix may use; a finding still unfixed
  /// after it is deferred to the human reviewer instead of halting the chain.
  final int reviewMaxRung;

  static const workspaceGates = {'chain-gate', 'bench'};

  Duration get agentIdle => Duration(minutes: agentIdleMinutes);
  Duration get agentMax => Duration(minutes: agentMaxMinutes);
  Duration get infraRetry => Duration(minutes: infraRetryMinutes);
  Duration get resumeWithin => Duration(minutes: resumeWithinMinutes);

  /// How long gate [name] (`agentctl <name> …`) may run.
  Duration gateTimeout(String name) => Duration(
    minutes: workspaceGates.contains(name)
        ? workspaceGateMinutes
        : stepGateMinutes,
  );

  static Budgets load(Workspace ws, {ConfigReader? read}) {
    final text = _configText(ws, read);
    if (text == null) return const Budgets();
    final node = (loadYaml(text) as YamlMap?)?['budgets'];
    if (node == null) return const Budgets();
    if (node is! YamlMap) throw GateError('$_configPath: budgets is not a map');
    const d = Budgets();
    int at(String key, int fallback) {
      final v = node[key];
      if (v == null) return fallback;
      if (v is! int || v < 1) {
        throw GateError('$_configPath: budgets.$key must be a positive int');
      }
      return v;
    }

    return Budgets(
      runTokens: at('run_tokens', d.runTokens),
      phaseTokens: at('phase_tokens', d.phaseTokens),
      maxTurns: at('max_turns', d.maxTurns),
      attemptsPerRung: at('attempts_per_rung', d.attemptsPerRung),
      overruns: at('overruns', d.overruns),
      disputesPerStep: at('disputes_per_step', d.disputesPerStep),
      briefTokens: at('brief_tokens', d.briefTokens),
      agentIdleMinutes: at('agent_idle_minutes', d.agentIdleMinutes),
      agentMaxMinutes: at('agent_max_minutes', d.agentMaxMinutes),
      stepGateMinutes: at('step_gate_minutes', d.stepGateMinutes),
      workspaceGateMinutes: at(
        'workspace_gate_minutes',
        d.workspaceGateMinutes,
      ),
      infraRetryMinutes: at('infra_retry_minutes', d.infraRetryMinutes),
      resumeWithinMinutes: at('resume_within_minutes', d.resumeWithinMinutes),
      lessonsMax: at('lessons_max', d.lessonsMax),
      stuckAfter: at('stuck_after', d.stuckAfter),
      skepticBatch: at('skeptic_batch', d.skepticBatch),
      reviewMaxRung: at('review_max_rung', d.reviewMaxRung),
      systemPrompt: switch (node['system_prompt']) {
        null => d.systemPrompt,
        final String v when v == 'append' || v == 'replace' => v,
        _ => throw GateError(
          '$_configPath: budgets.system_prompt must be append or replace',
        ),
      },
    );
  }
}

/// Where a ladder role starts and stops; null keeps the ladder's own end.
class RoleRungs {
  const RoleRungs({this.start, this.max});

  final int? start;
  final int? max;
}

/// The escalation ladder (`ladder:` and `roles:` in
/// `tool/agentctl/config.yaml`): its rungs, and per ladder role the rung it
/// starts at and the last one it may use. No key: today's five rungs, every
/// role from rung 1 to the last.
class LadderConfig {
  const LadderConfig({this.rungs = defs.ladder, this.roles = const {}});

  final List<defs.Rung> rungs;
  final Map<String, RoleRungs> roles;

  int startRung(String role) => roles[role]?.start ?? 1;
  int maxRung(String role) => roles[role]?.max ?? rungs.length;

  static const _models = ['haiku', 'sonnet', 'opus'];
  static const _efforts = ['low', 'medium', 'high'];

  static LadderConfig load(Workspace ws, {ConfigReader? read}) {
    final text = _configText(ws, read);
    if (text == null) return const LadderConfig();
    final root = loadYaml(text) as YamlMap?;
    final rungs = _rungs(root?['ladder']);
    return LadderConfig(
      rungs: rungs,
      roles: _roles(root?['roles'], rungs.length),
    );
  }

  static List<defs.Rung> _rungs(Object? node) {
    if (node == null) return defs.ladder;
    if (node is! YamlList || node.isEmpty) {
      throw GateError('$_configPath: ladder must be a non-empty list');
    }
    String field(int i, YamlMap entry, String key, List<String> allowed) {
      final v = entry[key];
      if (v is! String || !allowed.contains(v)) {
        throw GateError(
          '$_configPath: ladder[$i].$key must be one of ${allowed.join(', ')}',
        );
      }
      return v;
    }

    return [
      for (final (i, entry) in node.indexed)
        defs.Rung(
          i + 1,
          field(i, _rungMap(i, entry), 'model', _models),
          field(i, _rungMap(i, entry), 'effort', _efforts),
        ),
    ];
  }

  static YamlMap _rungMap(int i, Object? entry) {
    if (entry is YamlMap) return entry;
    throw GateError('$_configPath: ladder[$i] needs a model and an effort');
  }

  static Map<String, RoleRungs> _roles(Object? node, int rungCount) {
    if (node == null) return const {};
    if (node is! YamlMap) throw GateError('$_configPath: roles is not a map');
    final out = <String, RoleRungs>{};
    for (final MapEntry(:key, :value) in node.entries) {
      final name = '$key';
      if (defs.roles[name]?.onLadder != true) {
        throw GateError(
          '$_configPath: roles.$name is not a ladder role '
          '(${[for (final r in defs.roles.values)
            if (r.onLadder) r.name].join(', ')})',
        );
      }
      if (value is! YamlMap) {
        throw GateError(
          '$_configPath: roles.$name needs start_rung and/or max_rung',
        );
      }
      int? rung(String field) {
        final v = value[field];
        if (v == null) return null;
        if (v is! int || v < 1 || v > rungCount) {
          throw GateError(
            '$_configPath: roles.$name.$field must be a rung from 1 to '
            '$rungCount',
          );
        }
        return v;
      }

      final start = rung('start_rung');
      final max = rung('max_rung');
      if ((start ?? 1) > (max ?? rungCount)) {
        throw GateError(
          '$_configPath: roles.$name start_rung ${start ?? 1} is beyond its '
          'max_rung ${max ?? rungCount}',
        );
      }
      out[name] = RoleRungs(start: start, max: max);
    }
    return out;
  }
}

/// A global `forbid_global:` rule of `tool/agentctl/config.yaml`: a regex that
/// no `lib/` line of any step may add, and why.
class ForbidRule {
  const ForbidRule(this.pattern, this.why);

  final String pattern;
  final String why;

  RegExp get regExp => RegExp(pattern);

  /// Empty when the file or the key is absent.
  static List<ForbidRule> load(Workspace ws, {ConfigReader? read}) {
    final text = _configText(ws, read);
    if (text == null) return const [];
    final node = (loadYaml(text) as YamlMap?)?['forbid_global'];
    if (node == null) return const [];
    if (node is! YamlList) {
      throw GateError('$_configPath: forbid_global is not a list');
    }
    return [for (final (i, entry) in node.indexed) _parse(i, entry)];
  }

  static ForbidRule _parse(int index, Object? entry) {
    String field(String key) {
      final v = entry is YamlMap ? entry[key] : null;
      if (v is! String || v.trim().isEmpty) {
        throw GateError(
          '$_configPath: forbid_global[$index] needs a non-empty $key',
        );
      }
      return v;
    }

    final rule = ForbidRule(field('pattern'), field('why'));
    try {
      rule.regExp;
    } on FormatException catch (e) {
      throw GateError(
        '$_configPath: forbid_global[$index] pattern does not compile: '
        '${e.message}',
      );
    }
    return rule;
  }
}
