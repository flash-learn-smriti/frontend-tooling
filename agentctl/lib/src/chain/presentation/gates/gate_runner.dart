import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/gates/domain/deps.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart' show tail;
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — GateRunner only wires gate execution to ledger, status, clock and git

@LazySingleton(scope: 'run')
class GateRunner with RunAccess {
  GateRunner({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.ledger,
    required this.gates,
    required this.status,
    required this.clock,
    required this.support,
    required this.dependencies,
    required this.git,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final Ledger ledger;
  final Gates gates;
  final StatusFile status;
  final Clock clock;
  final RunSupport support;
  final Dependencies dependencies;
  final GitRepositoryInterface git;

  Future<GateOutcome> runGate(List<String> args, {String key = ''}) async {
    final List<String> problems = await pubspecProblems(
      ws,
      selfHosting: selfHosting,
      git: git,
    );
    if (problems.isNotEmpty) {
      throw dependencies.dependencyHalt(_whereOf(args, key), problems);
    }
    final GateOutcome? overridden = _spendOverride(args, key);
    if (overridden != null) {
      return overridden;
    }
    if (dependenciesStale(ws)) {
      log('    (a pubspec changed: resolving dependencies before the gate)');
      await dependencies.resolve(_whereOf(args, key));
    }
    final GateOutcome g = await _gateOnce(args, key);
    if (g.ok || !offlineFailure(g)) {
      return g;
    }
    return _retryOffline(args, key);
  }

  Future<GateOutcome> _retryOffline(List<String> args, String key) async {
    log(
      '    gate ${args.first} hit an infrastructure failure (pub.dev '
      'unreachable); resolving dependencies and running it again',
    );
    await dependencies.resolve(_whereOf(args, key));
    await support.sleep(const Duration(seconds: 30), key: key);
    final GateOutcome g = await _gateOnce(args, key);
    if (!g.ok && offlineFailure(g)) {
      throw Halt(
        'gate ${args.first}',
        'the gate reached for pub.dev twice; no agent can fix that',
        details: fenced(g.feedback, 'json'),
      );
    }
    return g;
  }

  String _whereOf(List<String> args, String key) =>
      key.isEmpty ? 'gate ${args.first}' : key;

  GateOutcome? _spendOverride(List<String> args, String key) {
    final GateOverride? o = pendingOverride;
    if (o == null || o.key != key) {
      return null;
    }
    pendingOverride = null;
    overrideReason = o.reason;
    ledger.record(LedgerRow.override(key: key, reason: o.reason));
    log('    gate ${args.first}: overridden by a human — ${o.reason}');
    currentKey = key;
    return GateOutcome(0, <String, Object?>{
      'gate': args.first,
      'ok': true,
      'summary': 'overridden: ${o.reason}',
    }, '');
  }

  static bool offlineFailure(GateOutcome g) =>
      _offline.hasMatch(g.raw) || _offline.hasMatch(jsonEncode(g.json));

  static final RegExp _offline = RegExp(
    r"Failed host lookup: '?pub\.dev|pub\.dev/api/|"
    'Got socket error trying to find package',
  );

  bool _isDevice(String key) {
    final String id = key.split('/').first;
    return <TestSpec>[
      for (final Chain c in plan.chains)
        for (final Step s in c.steps)
          if (s.id == id) ...s.tests,
    ].any((TestSpec t) => isIntegrationTest(t.file));
  }

  Future<GateOutcome> _gateOnce(List<String> args, String key) async {
    final DateTime started = clock.now();
    final String where = key.isEmpty ? 'gate ${args.first}' : key;
    GateOutcome g = await _launchGate(args, key, where);
    if (_wasLost(g)) {
      log(_rerunNotice(args, g));
      g = await _launchGate(args, key, where);
      if (g.timedOut) {
        throw _timedOutTwice(args, key, g);
      }
    }
    ledger.record(_gateRow(args, key, g, started));
    log('    gate ${args.first}: ${g.ok ? '✔' : '✘'} ${g.summary}');
    if (!g.ok) {
      g.evidence = _evidence(g);
    }
    return g;
  }

  static bool _wasLost(GateOutcome g) =>
      g.timedOut || g.exitCode < 0 || g.exitCode == 137;

  static String _rerunNotice(List<String> args, GateOutcome g) => g.timedOut
      ? '    gate ${args.first} timed out; running it again'
      : '    gate ${args.first} was killed (exit ${g.exitCode}); running it again';

  Halt _timedOutTwice(List<String> args, String key, GateOutcome g) => Halt(
    'gate ${args.first}',
    'the gate timed out twice',
    details:
        'Past ${budgets.gateTimeout(args.first, device: _isDevice(key)).inMinutes} minutes both '
        'times (`budgets:` in `${HostProfile.current.agentctlPath('config.yaml')}`). A hang is a '
        'defect of the code under test or of the machine, not something '
        'another agent attempt fixes.\n\n'
        '${fenced(tail(g.raw, 30), 'text')}',
    step: key.contains('/') ? key.split('/').first : '',
  );

  LedgerRow _gateRow(
    List<String> args,
    String key,
    GateOutcome g,
    DateTime started,
  ) {
    final Object? packagesRun = g.json['packages_run'];
    final Object? cached = g.json['cached'];
    return LedgerRow.gate(
      gate: args.join(' '),
      key: key,
      ok: g.ok,
      exit: g.exitCode,
      summary: g.summary,
      seconds: clock.now().difference(started).inSeconds,
      packagesRun: packagesRun is int ? packagesRun : null,
      packagesCached: cached is List ? cached.length : null,
    );
  }

  List<String> _cacheFlag(List<String> args) {
    if (!_cachedGates.contains(args.first)) {
      return const <String>[];
    }
    final bool ran = ledger.rows().any(
      (LedgerRow r) => r is GateRow && r.gate.startsWith('${args.first} '),
    );
    return ran ? const <String>[] : const <String>['--no-cache'];
  }

  static const Set<String> _cachedGates = <String>{'chain-gate', 'chain-tests'};

  Future<GateOutcome> _launchGate(
    List<String> args,
    String key,
    String where,
  ) async {
    currentKey = key;
    status.update(
      chain: tag,
      key: where,
      role: 'gate',
      model: '',
      state: 'gate',
    );
    final DateTime started = clock.now();
    final GateOutcome g = await gates.run(<String>[
      ...args,
      ..._cacheFlag(args),
    ], device: _isDevice(key));
    if (g.timedOut) {
      ledger.record(
        LedgerRow.gateWatchdog(
          key: key,
          gate: args.join(' '),
          seconds: clock.now().difference(started).inSeconds,
        ),
      );
    }
    await support.requireProtected(where);
    return g;
  }

  String _evidence(GateOutcome g) {
    final Object? details = _details(g);
    return details is Map
        ? reportEvidence(details.cast<String, Object?>())
        : '';
  }

  Object? _details(GateOutcome g) {
    final String? report = g.report;
    if (report == null || !ws.exists(report)) {
      return g.json['details'];
    }
    try {
      return (jsonDecode(ws.read(report)) as Map<String, Object?>)['details'];
    } on FormatException {
      return null;
    }
  }
}
