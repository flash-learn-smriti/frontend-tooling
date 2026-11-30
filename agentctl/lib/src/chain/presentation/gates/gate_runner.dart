import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/gates/domain/deps.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart' show tail;
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// Runs the gates of a run: the override, the stale-pubspec resolve, the
/// pub.dev retry, the watchdog and the ledger row.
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

  /// Runs gate [args], recording [key], the unit of work, in the ledger.
  Future<GateOutcome> runGate(List<String> args, {String key = ''}) async {
    // Checked before every gate, stale or not: a pubspec the orchestrator
    // commits after this gate must hold no source agents may not add.
    final problems = await pubspecProblems(
      ws,
      selfHosting: selfHosting,
      git: git,
    );
    if (problems.isNotEmpty) {
      throw dependencies.dependencyHalt(
        key.isEmpty ? 'gate ${args.first}' : key,
        problems,
      );
    }
    final overridden = _spendOverride(args, key);
    if (overridden != null) return overridden;
    if (dependenciesStale(ws)) {
      log('    (a pubspec changed: resolving dependencies before the gate)');
      await dependencies.resolve(key.isEmpty ? 'gate ${args.first}' : key);
    }
    var g = await _gateOnce(args, key);
    if (!g.ok && offlineFailure(g)) {
      log(
        '    gate ${args.first} hit an infrastructure failure (pub.dev '
        'unreachable); resolving dependencies and running it again',
      );
      await dependencies.resolve(key.isEmpty ? 'gate ${args.first}' : key);
      await support.sleep(const Duration(seconds: 30), key: key);
      g = await _gateOnce(args, key);
      if (!g.ok && offlineFailure(g)) {
        throw Halt(
          'gate ${args.first}',
          'the gate reached for pub.dev twice; no agent can fix that',
          details: fenced(g.feedback, 'json'),
        );
      }
    }
    return g;
  }

  /// The passing verdict that replaces gate [args] of unit [key] when a human
  /// overrode it, once; null for every other gate run.
  GateOutcome? _spendOverride(List<String> args, String key) {
    final o = pendingOverride;
    if (o == null || o.key != key) return null;
    pendingOverride = null;
    overrideReason = o.reason;
    ledger.record(LedgerRow.override(key: key, reason: o.reason));
    log('    gate ${args.first}: overridden by a human — ${o.reason}');
    currentKey = key;
    return GateOutcome(0, {
      'gate': args.first,
      'ok': true,
      'summary': 'overridden: ${o.reason}',
    }, '');
  }

  /// A gate that failed resolving packages rather than on the code: the
  /// sandbox is offline, so pub reaching for pub.dev means stale resolution.
  static bool offlineFailure(GateOutcome g) =>
      _offline.hasMatch(g.raw) || _offline.hasMatch(jsonEncode(g.json));

  static final _offline = RegExp(
    r"Failed host lookup: '?pub\.dev|pub\.dev/api/|"
    r'Got socket error trying to find package',
  );

  /// Whether the step [key] names has an integration file.
  bool _isDevice(String key) {
    final id = key.split('/').first;
    return [
      for (final c in plan.chains)
        for (final s in c.steps)
          if (s.id == id) ...s.tests,
    ].any((t) => isIntegrationTest(t.file));
  }

  Future<GateOutcome> _gateOnce(List<String> args, String key) async {
    final started = clock.now();
    final where = key.isEmpty ? 'gate ${args.first}' : key;
    var g = await _launchGate(args, key, where);
    if (g.timedOut || g.exitCode < 0 || g.exitCode == 137) {
      log(
        g.timedOut
            ? '    gate ${args.first} timed out; running it again'
            : '    gate ${args.first} was killed (exit ${g.exitCode}); running it again',
      );
      g = await _launchGate(args, key, where);
      if (g.timedOut) {
        throw Halt(
          'gate ${args.first}',
          'the gate timed out twice',
          details:
              'Past ${budgets.gateTimeout(args.first, device: _isDevice(key)).inMinutes} minutes both '
              'times (`budgets:` in `tool/agentctl/config.yaml`). A hang is a '
              'defect of the code under test or of the machine, not something '
              'another agent attempt fixes.\n\n'
              '${fenced(tail(g.raw, 30), 'text')}',
          step: key.contains('/') ? key.split('/').first : '',
        );
      }
    }
    final packagesRun = g.json['packages_run'];
    final cached = g.json['cached'];
    ledger.record(
      LedgerRow.gate(
        gate: args.join(' '),
        key: key,
        ok: g.ok,
        exit: g.exitCode,
        summary: g.summary,
        seconds: clock.now().difference(started).inSeconds,
        packagesRun: packagesRun is int ? packagesRun : null,
        packagesCached: cached is List ? cached.length : null,
      ),
    );
    log('    gate ${args.first}: ${g.ok ? '✔' : '✘'} ${g.summary}');
    if (!g.ok) g.evidence = _evidence(g);
    return g;
  }

  /// `--no-cache` for the first chain gate of this chain: the end of a chain
  /// is every test, run in full (W71). Once a chain-gate run is on the
  /// ledger, re-runs may skip the packages that passed on the same inputs.
  List<String> _cacheFlag(List<String> args) {
    if (args.first != 'chain-gate') return const [];
    final ran = ledger.rows().any(
      (r) => r is GateRow && r.gate.startsWith('chain-gate '),
    );
    return ran ? const [] : const ['--no-cache'];
  }

  /// One run of gate [args]: marks the status, runs it under the watchdog,
  /// checks nothing protected changed, and records a kill.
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
    final started = clock.now();
    final g = await gates.run([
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

  /// The failing output in [g]'s report, cut down for the next brief.
  String _evidence(GateOutcome g) {
    final report = g.report;
    if (report == null || !ws.exists(report)) return '';
    try {
      final details = (jsonDecode(ws.read(report)) as Map)['details'];
      return details is Map
          ? reportEvidence(details.cast<String, Object?>())
          : '';
    } on FormatException {
      return '';
    }
  }
}
