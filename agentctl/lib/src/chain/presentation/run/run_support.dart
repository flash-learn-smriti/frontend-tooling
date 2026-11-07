import 'dart:async';

import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// Small helpers every part of a run shares: best-effort writes, the status
/// file's sleep, the protected-path check and agentctl's own files.
@LazySingleton(scope: 'run')
class RunSupport with RunAccess {
  RunSupport({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.repo,
    required this.infra,
    required this.status,
    required this.clock,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final Repo repo;
  final InfraRetry infra;
  final StatusFile status;
  final Clock clock;

  /// Reads a file of agentctl's own (prompt, template) from the trusted root.
  String readAgentctl(String rel) => (root?.read ?? ws.read)(rel);

  /// [body], with any failure only logged.
  Future<void> quiet(String what, FutureOr<void> Function() body) async {
    try {
      await body();
    } on Object catch (e) {
      log('  (could not write $what: $e)');
    }
  }

  /// A sleep the status file explains, so nobody takes it for a hang.
  Future<void> sleep(Duration d, {required String key}) {
    status.update(
      chain: tag,
      key: key,
      state: 'sleeping',
      until: clock.now().add(d),
    );
    return clock.sleep(d);
  }

  /// Halts when an agent or a gate left a protected path differing from
  /// HEAD: the next hook, gate or compile would run it outside any sandbox.
  /// Never reverted: a human needs to see it.
  Future<void> requireProtected(String key, {String step = ''}) async {
    final changed = await repo.protectedChanges(selfHosting: selfHosting);
    if (changed.isEmpty) return;
    throw Halt(
      key,
      'a protected path was modified',
      details: [
        for (final c in changed.take(20)) '- `$c`',
        '',
        'No agent or gate may write these. Find out what wrote them before '
            'anything runs again; then discard the change or commit it with an '
            '"Agent-Phase: human" trailer.',
      ].join('\n'),
      step: step,
    );
  }

  void markGatePhase(String key) => InProgress(
    chain: tag,
    key: key,
    role: 'gate',
    rung: 1,
    attempt: 0,
    session: '',
    model: '',
    effort: '',
  ).save(paths.inProgress, files: ws.files);

  /// Runs a GitHub write that is only for show, with the short budget. A
  /// failure is logged and flagged for the next sync; true when the write
  /// went through.
  Future<bool> display(String what, Future<void> Function() write) async {
    try {
      await InfraRetry.display(write);
      return true;
    } on GateError catch (e) {
      log('  (could not update $what: ${e.message})');
    } on FormatException catch (e) {
      log('  (could not update $what: ${e.message})');
    }
    writeAtomic(paths.needsSync, '', files: ws.files);
    return false;
  }

  String date() => clock.now().toIso8601String().substring(0, 10);
}
