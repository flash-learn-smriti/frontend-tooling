import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/chain_tiers.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/package_paths.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart' show Supervisor;
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';

bool hasRed(Step s) => s.tdd != 'none' && s.tdd != 'refactor';

mixin RunAccess {
  RunContext get ctx;
  RunStateStore get store;

  String get topic => ctx.topic;
  int get chainNumber => ctx.chainNumber;

  bool get selfHosting => ctx.selfHosting;

  TrustedRoot? get root => ctx.root;

  BoardRepositoryInterface? get board => ctx.board;
  String get sdk => ctx.sdk;
  Log get log => ctx.log;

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
  set plan(Plan v) => store.update((RunState s) => s.copyWith(plan: v));

  Chain get chain => store.value.chain!;
  set chain(Chain v) => store.update((RunState s) => s.copyWith(chain: v));

  String get baseRef => store.value.baseRef;
  set baseRef(String v) => store.update((RunState s) => s.copyWith(baseRef: v));

  String get prBase => store.value.prBase;
  set prBase(String v) => store.update((RunState s) => s.copyWith(prBase: v));

  List<TrailerCommit> get commits => store.value.commits;
  set commits(List<TrailerCommit> v) =>
      store.update((RunState s) => s.copyWith(commits: v));

  PullRequest? get pr => store.value.pr;
  set pr(PullRequest? v) => store.update((RunState s) => s.copyWith(pr: v));

  Issue? get chainIssue => store.value.chainIssue;
  set chainIssue(Issue? v) =>
      store.update((RunState s) => s.copyWith(chainIssue: v));

  String get stackLine => store.value.stackLine;
  set stackLine(String v) =>
      store.update((RunState s) => s.copyWith(stackLine: v));

  int? get featureIssue => store.value.featureIssue;
  set featureIssue(int? v) =>
      store.update((RunState s) => s.copyWith(featureIssue: v));

  String get lessonsAdded => store.value.lessonsAdded;
  set lessonsAdded(String v) =>
      store.update((RunState s) => s.copyWith(lessonsAdded: v));

  GateOverride? get pendingOverride => store.value.pendingOverride;
  set pendingOverride(GateOverride? v) =>
      store.update((RunState s) => s.copyWith(pendingOverride: v));

  String? get overrideReason => store.value.overrideReason;
  set overrideReason(String? v) =>
      store.update((RunState s) => s.copyWith(overrideReason: v));

  AgentOutcome? get lastAgent => store.value.lastAgent;
  set lastAgent(AgentOutcome? v) =>
      store.update((RunState s) => s.copyWith(lastAgent: v));

  String? get retryUnit => store.value.retryUnit;
  set retryUnit(String? v) =>
      store.update((RunState s) => s.copyWith(retryUnit: v));

  bool get retryExhausted => store.value.retryExhausted;
  set retryExhausted(bool v) =>
      store.update((RunState s) => s.copyWith(retryExhausted: v));

  bool get haltStale => store.value.haltStale;
  set haltStale(bool v) =>
      store.update((RunState s) => s.copyWith(haltStale: v));

  String get currentKey => store.value.currentKey;
  set currentKey(String v) =>
      store.update((RunState s) => s.copyWith(currentKey: v));

  bool get interruptRecorded => store.value.interruptRecorded;
  set interruptRecorded(bool v) =>
      store.update((RunState s) => s.copyWith(interruptRecorded: v));

  String get where => currentKey.isEmpty ? 'preflight' : currentKey;

  bool inRunPackages(String path) =>
      inAnyPackage(path, selfHosting: selfHosting);

  bool has(String phase, {String? step, String? review, String? finding}) =>
      commits.any(
        (TrailerCommit c) =>
            c.chain == tag &&
            c.phase == phase &&
            (step == null || c.step == step) &&
            (review == null || c.review == review) &&
            (finding == null || c.findings.contains(finding)),
      );

  bool hasRung(String phase) => commits.any(
    (TrailerCommit c) =>
        c.chain == tag &&
        c.phase == phase &&
        (int.tryParse(c.trailers['Rung'] ?? '') ?? 0) > 0,
  );

  TrailerCommit? lastFor(String step) =>
      commits.where((TrailerCommit c) => c.step == step).lastOrNull;

  bool _mutationDone(Step s) =>
      ctx.ledger?.rows().whereType<MutationRow>().any(
        (MutationRow r) => r.key == '${s.id}/mutation',
      ) ??
      true;

  String nextUnit() {
    for (final Step s in chain.steps) {
      final String? unit = _stepUnit(s);
      if (unit != null) {
        return unit;
      }
    }
    if (!chainTiersDone(HostProfile.current.platforms, has, hasRung)) {
      return 'chain-gate';
    }
    return _reviewUnit();
  }

  String? _stepUnit(Step s) {
    if (has('done', step: s.id)) {
      return null;
    }
    return _beforeGreenUnit(s) ?? _fromGreenUnit(s);
  }

  String? _beforeGreenUnit(Step s) {
    if (s.declaresDeps && !has('deps', step: s.id)) {
      return '${s.id}/deps';
    }
    if (hasRed(s) && !has('red', step: s.id)) {
      return '${s.id}/red';
    }
    if (s.tdd != 'characterize' && !has('green', step: s.id)) {
      return '${s.id}/green';
    }
    return null;
  }

  String _fromGreenUnit(Step s) {
    if (hasRed(s) && has('green', step: s.id) && !_mutationDone(s)) {
      return '${s.id}/mutation';
    }
    if (s.goldens.isNotEmpty && !has('snap', step: s.id)) {
      return '${s.id}/snap';
    }
    if (!has('polish', step: s.id)) {
      return '${s.id}/polish';
    }
    return '${s.id}/check';
  }

  String _reviewUnit() {
    for (final String stage in <String>['spec', 'quality']) {
      if (!has('review', review: stage)) {
        return 'review/$stage';
      }
    }
    return has('wrapup') ? 'finished' : 'wrapup';
  }

  Map<String, String> trailersFor(
    String phase, {
    String step = '',
    String review = '',
    String finding = '',
    int rung = 0,
  }) => <String, String>{
    'Topic': topic,
    'Chain': tag,
    'Step': step,
    'Phase': phase,
    'Review': review,
    'Finding': finding,
    if (rung > 0) 'Rung': '$rung',
  };
}
