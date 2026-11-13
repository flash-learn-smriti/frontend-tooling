import 'dart:convert';
import 'dart:math' hide log;

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/agents/ladder.dart';
import 'package:agentctl/src/chain/presentation/agents/lessons.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/gates/domain/human_only_failures.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope, Halt;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// The chain gate, its fixer and the report-only benchmark.
@LazySingleton(scope: 'run')
class ChainGate with RunAccess {
  ChainGate({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.git,
    required this.ladder,
    required this.gateRunner,
    required this.committer,
    required this.support,
    required this.lessons,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final GitRepositoryInterface git;
  final Ladder ladder;
  final GateRunner gateRunner;
  final Committer committer;
  final RunSupport support;
  final Lessons lessons;

  Future<void> runChainGate() async {
    if (has('chain-gate')) return;
    log('▶ chain gate  whole chain diff');
    final gate = GateCall.chainGate(
      topic,
      tag,
      base: await committer.chainBase(),
    ).toArgs();
    final rung = await greenOrFix('chain-gate', gate, 'chain $tag');
    await committer.commitPhase(
      subject: 'chore($topic): chain $tag green',
      trailers: trailersFor('chain-gate', rung: rung),
      scope: CommitScope(allowed: inRunPackages),
    );
  }

  /// Report-only benchmark medians for the PR body. Kept in the state dir, not
  /// committed: a timing is a fact about this machine, not about the code.
  Future<void> runBench() async {
    if (ws.files.exists(paths.bench(tag))) return;
    log('▶ bench  report-only timings');
    final g = await gateRunner.runGate(GateCall.bench(topic).toArgs());
    if (g.broken) return;
    writeAtomic(paths.bench(tag), jsonEncode(g.json), files: ws.files);
  }

  /// Runs [gate]; while it's red, the fixer climbs the ladder. Returns the
  /// rung that got it green (0 when it already was).
  Future<int> greenOrFix(String key, List<String> gate, String what) async {
    final record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: support.clock,
    );
    GateOutcome? g;
    if (record == null || record.key != key || record.role == 'gate') {
      support.markGatePhase(key);
      g = await gateRunner.runGate(gate, key: key);
      if (g.ok) return 0;
      final human = humanOnlyFailures(
        g.json['failing_packages'],
        selfHosting: selfHosting,
      );
      if (human.isNotEmpty) {
        throw Halt(
          where,
          '${human.join(', ')} is red and no agent may write it here',
          details: fenced(g.feedback, 'json'),
        );
      }
    }
    var head = await git.head().orThrow();
    if (g != null && _onlyTestsFail(g)) {
      final rung = await _fixPackages(key, g, what);
      g = await gateRunner.runGate(gate, key: key);
      if (g.ok) return rung;
      head = await git.head().orThrow();
    }
    final r = await ladder.climb(
      key: key,
      role: role('fixer'),
      gate: gate,
      phase: 'fix',
      step: key,
      prior: [?g],
      brief: (rung, failures, notes) => sections([
        ('', 'You are the **fixer** for $what of **$topic**.'),
        (
          'Your task',
          'The workspace gate is red. Fix exactly what it reports '
              '(tests, lint, format, diff coverage). Minimal changes in the '
              "repository's conventions. You may add tests or strengthen "
              'assertions; never delete a test, weaken an assertion or add '
              '`//'
              ' ignore:`. Coverage below 90 %: add tests for the uncovered '
              'lines listed. `agentctl_coverage` red: tool/agentctl\'s line '
              'coverage fell below its floor (`coverage_floor` in the spec\'s '
              'requirements.md); add unit tests for the code this chain added '
              'or left untested. Never lower `coverage_floor`. A failure this chain did not cause: say so in '
              '`notes` and leave it.',
        ),
        (
          'Ground rules',
          groundRules(
            worktree: ws.root,
            writes: true,
            selfCheck: 'quick $topic --since=$head',
          ),
        ),
        ('What the gate reports', failuresSection(failures)),
        ('Chain', 'Steps: `${chain.dir}/`. Plan: `${plan.dir}/plan.md`.'),
        ('Lessons from earlier chains', lessons.forRole(role('fixer'))),
        ('Diagnosis of earlier failures', notes ?? ''),
      ]),
    );
    return r.rung;
  }

  /// Whether [g], a workspace gate, failed only on tests it could pin to
  /// packages.
  static bool _onlyTestsFail(GateOutcome g) {
    final checks = g.json['checks'];
    final failing = g.json['failing_packages'];
    return checks is Map &&
        failing is Map &&
        failing.isNotEmpty &&
        checks.entries.every((e) => e.value == true || e.key == 'test');
  }

  /// One fixer per package [g] names, each told only that package's failing
  /// tests: a scoped brief instead of one fixer facing the whole workspace.
  /// Returns the highest rung used.
  Future<int> _fixPackages(String key, GateOutcome g, String what) async {
    var top = 0;
    final failing = (g.json['failing_packages']! as Map)
        .cast<String, Object?>();
    for (final MapEntry(key: dir, value: tests) in failing.entries) {
      final head = await git.head().orThrow();
      final names = [...?(tests as List?)?.map((t) => '- $t')];
      final r = await ladder.climb(
        key: '$key/${dir.split('/').last}',
        role: role('fixer'),
        gate: GateCall.quick(topic, since: head).toArgs(),
        phase: 'fix',
        step: key,
        packages: dir,
        brief: (rung, failures, notes) => sections([
          (
            '',
            'You are the **fixer** for $what of **$topic**: package `$dir`.',
          ),
          (
            'Your task',
            'The workspace gate is red in `$dir` only. Make its tests pass. '
                'The cause may be a change this chain made to a package `$dir` '
                'depends on: fix it where it is wrong. Minimal changes; never '
                'delete a test, weaken an assertion or add `//'
                ' ignore:`. A '
                'failure this chain did not cause: say so in `notes` and leave '
                'it.',
          ),
          (
            'Failing tests',
            names.isEmpty
                ? 'None named: `$dir` failed to build. Run its tests to see why.'
                : names.join('\n'),
          ),
          (
            'Ground rules',
            groundRules(
              worktree: ws.root,
              writes: true,
              selfCheck: 'quick $topic --since=$head',
            ),
          ),
          ('Previous attempts', failuresSection(failures)),
          ('Lessons from earlier chains', lessons.forRole(role('fixer'))),
          ('Diagnosis of earlier failures', notes ?? ''),
        ]),
      );
      top = max(top, r.rung);
    }
    return top;
  }
}
