/// `agentctl run-chain <topic> <NN>`: one autonomous chain run. Code decides
/// every transition; agents only write code, tests and findings. Git trailers
/// record each phase boundary, so re-running the same command resumes.
library;

import 'dart:async';

import 'package:injectable/injectable.dart';

import '../../orchestrator/ledger.dart';
import '../../orchestrator/paths.dart';
import '../../orchestrator/repo.dart';
import '../../orchestrator/retry.dart';
import '../../orchestrator/status.dart';
import '../../orchestrator/supervisor.dart' show Interrupted;
import '../../result.dart';
import '../../workspace.dart';
import '../domain/entities/run_context.dart';
import '../domain/entities/run_state.dart';
import 'agents/budget_guard.dart';
import 'gates/chain_gate.dart';
import 'phases/step_pipeline.dart';
import 'report/github_reporter.dart';
import 'review/review_pipeline.dart';
import 'run/dependencies.dart';
import 'run/halt_reporter.dart';
import 'run/preflight.dart';
import 'run/run_access.dart';
import 'run/run_support.dart';
import 'run/wrap_up.dart';

export '../domain/chain_titles.dart';
export '../domain/entities/review_state.dart';

@LazySingleton(scope: 'run')
class ChainRun with RunAccess {
  ChainRun({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.ledger,
    required this.status,
    required this.preflighter,
    required this.pipeline,
    required this.chainGate,
    required this.review,
    required this.wrap,
    required this.haltReporter,
    required this.budgetGuard,
    required this.dependencies,
    required this.reporter,
    required this.support,
  });

  final Workspace ws;
  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final StatePaths paths;
  final Ledger ledger;

  /// What `agentctl status` shows; the agent's stream keeps it fresh.
  final StatusFile status;
  final Preflight preflighter;
  final StepPipeline pipeline;
  final ChainGate chainGate;
  final ReviewPipeline review;
  final WrapUp wrap;
  final HaltReporter haltReporter;
  final BudgetGuard budgetGuard;
  final Dependencies dependencies;
  final GitHubReporter reporter;
  final RunSupport support;

  Future<void> reportHalt(Halt h) => haltReporter.reportHalt(h);

  void recordInterrupt() => haltReporter.recordInterrupt();

  Future<void> syncGitHub(String status, {String narrative = ''}) =>
      reporter.syncGitHub(status, narrative: narrative);

  Future<bool> preflight() => preflighter.preflight();

  Future<void> resolveDependencies() => dependencies.resolveDependencies();

  // ---------------------------------------------------------------- state

  // -------------------------------------------------------------- the run

  /// Exit code asking the caller to start agentctl again: preflight's switch
  /// or restack changed the agentctl code this process already runs.
  static const restartCode = 75;

  /// Exit code of a run that stopped on the network, GitHub or an orchestrator
  /// error, not on the work: re-running it unchanged is right.
  static const infraCode = 3;

  /// Brackets the run on the ledger, so active time is the sum of the spans
  /// and halted time the gaps between them. A kill leaves no `run_end`.
  Future<int> run() async {
    await support.quiet(
      'the run record',
      () => ledger.record(const LedgerRow.runStart()),
    );
    int? exit;
    try {
      return exit = await _run();
    } finally {
      await support.quiet(
        'the run record',
        () => ledger.record(LedgerRow.runEnd(exit: exit)),
      );
    }
  }

  Future<int> _run() async {
    var preflighted = false;
    try {
      reconcileLedger();
      if (!await preflighter.preflight()) return restartCode;
      preflighted = true;
      if (ws.files.exists(paths.needsSync)) {
        await reporter.syncGitHub('running');
      }
      for (final s in chain.steps) {
        await pipeline.run(s);
      }
      await chainGate.runChainGate();
      await chainGate.runBench();
      await review.runReview('spec');
      await review.runReview('quality');
      await wrap.wrapUp();
      status.update(chain: tag, state: 'finished');
      return 0;
    } on Halt catch (h) {
      await haltReporter.reportHalt(h);
      return 1;
    } on HaltRepeated {
      return 1;
    } on Interrupted {
      rethrow;
    } on InfraFailure catch (e) {
      if (_interrupted) rethrow;
      await haltReporter.reportHalt(haltReporter.infraHalt(e));
      return infraCode;
    } on GateError catch (e) {
      // Before the PR exists there is nothing to report on: the caller says
      // what to fix.
      if (_interrupted || !preflighted) rethrow;
      await haltReporter.reportHalt(Halt(where, e.message));
      return 1;
    } on Object catch (e, st) {
      if (_interrupted) rethrow;
      await haltReporter.reportHalt(haltReporter.crashHalt(e, st));
      return infraCode;
    }
  }

  bool get _interrupted => supervisor?.stopping ?? false;

  void reconcileLedger() => budgetGuard.reconcileLedger();
}
