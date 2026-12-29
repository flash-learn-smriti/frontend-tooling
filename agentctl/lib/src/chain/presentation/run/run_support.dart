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

// quality-ignore: dependency-fan-out — each shared helper reads a different one of workspace, paths, repository, retry, status file and clock
// quality-ignore: cohesion — RunSupport is the shared seam for sleeps, protected-path checks, display writes and the gate phase marker, and sleep reads clock and status while requireProtected reads only repo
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

  String readAgentctl(String rel) => (root?.read ?? ws.read)(rel);

  Future<void> quiet(String what, FutureOr<void> Function() body) async {
    try {
      await body();
    } on Object catch (e) {
      log('  (could not write $what: $e)');
    }
  }

  Future<void> sleep(Duration d, {required String key}) {
    status.update(
      chain: tag,
      key: key,
      state: 'sleeping',
      until: clock.now().add(d),
    );
    return clock.sleep(d);
  }

  Future<void> requireProtected(String key, {String step = ''}) async {
    final List<String> changed = await repo.protectedChanges(
      selfHosting: selfHosting,
    );
    if (changed.isEmpty) {
      return;
    }
    throw Halt(
      key,
      'a protected path was modified',
      details: <String>[
        for (final String c in changed.take(20)) '- `$c`',
        '',
        'No agent or gate may write these. Find out what wrote them before anything runs again; then discard the change or commit it with an "Agent-Phase: human" trailer.',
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
