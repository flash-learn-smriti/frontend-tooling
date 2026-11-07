import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/package_paths.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart' show Supervisor;
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';

/// `none` and `refactor` steps have no tests to pin first.
bool hasRed(Step s) => s.tdd != 'none' && s.tdd != 'refactor';

/// Run context and state under the names the run's code reads and writes.
mixin RunAccess {
  RunContext get ctx;
  RunStateStore get store;

  String get topic => ctx.topic;
  int get chainNumber => ctx.chainNumber;

  /// `self_hosting` of the requirements at `HEAD` when the run started.
  bool get selfHosting => ctx.selfHosting;

  /// Where the run reads agentctl's prompts and templates from; null reads
  /// the worktree.
  TrustedRoot? get root => ctx.root;

  /// Null without a config: no board writes.
  BoardRepositoryInterface? get board => ctx.board;
  String get sdk => ctx.sdk;
  Log get log => ctx.log;

  /// Set when an interrupt ends the run: what then fails is the interrupt's
  /// doing, not a halt to report.
  Supervisor? get supervisor => ctx.supervisor;
  bool get retry => ctx.retry;
  String get historyPath => ctx.historyPath;
  Budgets get budgets => ctx.budgets;
  LadderConfig get ladderConfig => ctx.ladderConfig;
  DateTime get started => ctx.started;
  GateOverride? get gateOverride => ctx.gateOverride;
  String get tag => ctx.tag;
  String get featBranch => ctx.featBranch;
  String get branch => ctx.branch;

  Plan get plan => store.value.plan!;
  set plan(Plan v) => store.update((s) => s.copyWith(plan: v));

  Chain get chain => store.value.chain!;
  set chain(Chain v) => store.update((s) => s.copyWith(chain: v));

  /// What the chain branches from and its PR targets; `preflight` moves both
  /// onto the previous chain's branch while that chain is unmerged.
  String get baseRef => store.value.baseRef;
  set baseRef(String v) => store.update((s) => s.copyWith(baseRef: v));

  String get prBase => store.value.prBase;
  set prBase(String v) => store.update((s) => s.copyWith(prBase: v));

  List<TrailerCommit> get commits => store.value.commits;
  set commits(List<TrailerCommit> v) =>
      store.update((s) => s.copyWith(commits: v));

  PullRequest? get pr => store.value.pr;
  set pr(PullRequest? v) => store.update((s) => s.copyWith(pr: v));

  Issue? get chainIssue => store.value.chainIssue;
  set chainIssue(Issue? v) => store.update((s) => s.copyWith(chainIssue: v));

  /// What the PR sits on and the feature PR, for its body.
  String get stackLine => store.value.stackLine;
  set stackLine(String v) => store.update((s) => s.copyWith(stackLine: v));

  int? get featureIssue => store.value.featureIssue;
  set featureIssue(int? v) => store.update((s) => s.copyWith(featureIssue: v));

  String get lessonsAdded => store.value.lessonsAdded;
  set lessonsAdded(String v) =>
      store.update((s) => s.copyWith(lessonsAdded: v));

  /// `--override`: the one gate verdict a human replaces, checked against the
  /// halt on record in preflight and spent by `runGate`.
  GateOverride? get pendingOverride => store.value.pendingOverride;
  set pendingOverride(GateOverride? v) =>
      store.update((s) => s.copyWith(pendingOverride: v));

  /// The reason of an override `runGate` spent, until the phase commit
  /// carries it as `Agent-Override`.
  String? get overrideReason => store.value.overrideReason;
  set overrideReason(String? v) =>
      store.update((s) => s.copyWith(overrideReason: v));

  /// The last agent run of the ladder in progress, for a halt report.
  AgentOutcome? get lastAgent => store.value.lastAgent;
  set lastAgent(AgentOutcome? v) =>
      store.update((s) => s.copyWith(lastAgent: v));

  /// The unit a retried halt was about, until its ladder takes it up.
  String? get retryUnit => store.value.retryUnit;
  set retryUnit(String? v) => store.update((s) => s.copyWith(retryUnit: v));

  /// Whether that halt had spent the whole ladder.
  bool get retryExhausted => store.value.retryExhausted;
  set retryExhausted(bool v) =>
      store.update((s) => s.copyWith(retryExhausted: v));

  /// A halt memory was found and no longer applies: preflight deletes it
  /// once the run is going.
  bool get haltStale => store.value.haltStale;
  set haltStale(bool v) => store.update((s) => s.copyWith(haltStale: v));

  /// The unit of work last started, for the interrupt record.
  String get currentKey => store.value.currentKey;
  set currentKey(String v) => store.update((s) => s.copyWith(currentKey: v));

  bool get interruptRecorded => store.value.interruptRecorded;
  set interruptRecorded(bool v) =>
      store.update((s) => s.copyWith(interruptRecorded: v));

  /// The unit of work last started, for a halt no code named a place for.
  String get where => currentKey.isEmpty ? 'preflight' : currentKey;

  bool inRunPackages(String path) =>
      inAnyPackage(path, selfHosting: selfHosting);

  bool has(String phase, {String? step, String? review, String? finding}) =>
      commits.any(
        (c) =>
            c.chain == tag &&
            c.phase == phase &&
            (step == null || c.step == step) &&
            (review == null || c.review == review) &&
            (finding == null || c.finding == finding),
      );

  TrailerCommit? lastFor(String step) =>
      commits.where((c) => c.step == step).lastOrNull;

  /// The first unit of work not yet recorded by a commit.
  String nextUnit() {
    for (final s in chain.steps) {
      if (has('done', step: s.id)) continue;
      if (s.declaresDeps && !has('deps', step: s.id)) return '${s.id}/deps';
      if (hasRed(s) && !has('red', step: s.id)) return '${s.id}/red';
      if (s.tdd != 'characterize' && !has('green', step: s.id)) {
        return '${s.id}/green';
      }
      if (s.goldens.isNotEmpty && !has('snap', step: s.id)) {
        return '${s.id}/snap';
      }
      if (!has('polish', step: s.id)) return '${s.id}/polish';
      return '${s.id}/check';
    }
    if (!has('chain-gate')) return 'chain-gate';
    for (final stage in ['spec', 'quality']) {
      if (!has('review', review: stage)) return 'review/$stage';
    }
    if (!has('wrapup')) return 'wrapup';
    return 'finished';
  }

  Map<String, String> trailersFor(
    String phase, {
    String step = '',
    String review = '',
    String finding = '',
    int rung = 0,
  }) => {
    'Topic': topic,
    'Chain': tag,
    'Step': step,
    'Phase': phase,
    'Review': review,
    'Finding': finding,
    if (rung > 0) 'Rung': '$rung',
  };
}
