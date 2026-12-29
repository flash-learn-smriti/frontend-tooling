library;

import 'dart:async';

import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/exit_codes.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/gates/chain_gate.dart';
import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/review/review_pipeline.dart';
import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/chain/presentation/run/halt_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/preflight.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/chain/presentation/run/wrap_up.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart' show Interrupted;
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

export '../domain/chain_titles.dart';
export '../domain/entities/review_state.dart';

// quality-ignore: dependency-fan-out — the run orchestrator wires one collaborator per stage of the run loop, so its constructor is the wiring list itself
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

  void recordInterrupt() => haltReporter.recordInterrupt();

  Future<bool> preflight() => preflighter.preflight();

  static const int restartCode = chainRestartCode;

  static const int infraCode = chainInfraCode;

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
    bool preflighted = false;
    try {
      reconcileLedger();
      if (!await preflighter.preflight()) {
        return restartCode;
      }
      preflighted = true;
      await _runChain();
      return 0;
    } on Halt catch (h) {
      await haltReporter.reportHalt(h);
      return 1;
    } on HaltRepeated {
      return 1;
    } on Interrupted {
      rethrow;
    } on InfraFailure catch (e, st) {
      return _onInfraFailure(e, st);
    } on GateError catch (e, st) {
      return _onGateError(e, st, preflighted: preflighted);
    } on Object catch (e, st) {
      return _onCrash(e, st);
    }
  }

  Future<int> _onInfraFailure(InfraFailure e, StackTrace st) async {
    if (_interrupted) {
      Error.throwWithStackTrace(e, st);
    }
    await haltReporter.reportHalt(haltReporter.infraHalt(e));
    return infraCode;
  }

  Future<int> _onGateError(
    GateError e,
    StackTrace st, {
    required bool preflighted,
  }) async {
    if (_interrupted || !preflighted) {
      Error.throwWithStackTrace(e, st);
    }
    await haltReporter.reportHalt(Halt(where, e.message));
    return 1;
  }

  Future<int> _onCrash(Object e, StackTrace st) async {
    if (_interrupted) {
      Error.throwWithStackTrace(e, st);
    }
    await haltReporter.reportHalt(haltReporter.crashHalt(e, st));
    return infraCode;
  }

  Future<void> _runChain() async {
    if (ws.files.exists(paths.needsSync)) {
      await reporter.syncGitHub('running');
    }
    for (final Step s in chain.steps) {
      await pipeline.run(s);
    }
    await chainGate.runChainGate();
    await chainGate.runBench();
    await review.runReview('spec');
    await review.runReview('quality');
    await wrap.wrapUp();
    status.update(chain: tag, state: 'finished');
  }

  bool get _interrupted => supervisor?.stopping ?? false;

  void reconcileLedger() => budgetGuard.reconcileLedger();
}
