import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/phases/step_scope.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/chain/presentation/run/deps_applier.dart';
import 'package:agentctl/src/chain/presentation/run/plan_checker.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/result.dart' show GateError;
import 'package:agentctl/src/plan/domain/amendment_rules.dart';
import 'package:agentctl/src/plan/domain/entities/amendment.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope;
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

// quality-ignore: dependency-fan-out — PlanAmender is the one entry that applies an amendment, so it wires the agent launcher, committer, checker, deps applier and retry policy

@LazySingleton(scope: 'run')
class PlanAmender with RunAccess {
  PlanAmender({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.agents,
    required this.committer,
    required this.checker,
    required this.dependencies,
    required this.infra,
    required this.host,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final AgentLauncher agents;
  final Committer committer;
  final PlanChecker checker;
  final Dependencies dependencies;
  final InfraRetry infra;
  final HostEnvironment host;

  Future<Either<String, Amendment>> propose(
    Step s,
    Map<String, Object?> dispute,
    Map<String, Object?> verdict, {
    required String phase,
  }) async {
    final StepBrief context = stepContext(
      ws,
      plan,
      s,
      role('plan-amender'),
      budgets: budgets,
    );
    const JsonEncoder json = JsonEncoder.withIndent('  ');
    final Iterable<Step> later = chain.steps
        .skipWhile((Step c) => c.id != s.id)
        .skip(1);
    final AgentOutcome o = await agents.runFixed(
      key: '${s.id}/$phase/amend',
      role: role('plan-amender'),
      inlined: context.inlined,
      brief: sections(<(String, String)>[
        (
          '',
          'You are the **plan-amender** for step ${s.id} of **$topic**, '
              'chain $tag. The arbiter ruled the spec wrong on a dispute in '
              'the $phase phase.',
        ),
        ('The dispute', fenced(json.convert(dispute), 'json')),
        ('The ruling', fenced(json.convert(verdict), 'json')),
        ('Limits', 'at most $amendLineLimit changed lines in all'),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('', context.text),
        (
          'Later steps of the chain',
          <String>[
            for (final Step l in later)
              '### `${l.path}`\n\n${fenced(ws.read(l.path))}',
          ].join('\n\n'),
        ),
      ]),
    );
    return Amendment.fromResult(o.structured!);
  }

  bool isScopeOnly(Step disputed, Amendment a) {
    if (amendmentPathIssues(plan, disputed, a.edits.keys).isNotEmpty) {
      return false;
    }
    return a.edits.entries.every((MapEntry<String, String> e) {
      final Step after = Step.parse(e.key, e.value);
      if (after.issues.isNotEmpty || !ws.exists(e.key)) {
        return false;
      }
      return isScopeOnlyAmendment(Step.parse(e.key, ws.read(e.key)), after);
    });
  }

  Future<Either<String, String>> apply(Step s, Amendment a) async {
    final Map<String, String> before = _snapshot(s, a);
    final String? invalid = _invalidReason(s, a, before);
    if (invalid != null) {
      return Left<String, String>(invalid);
    }
    _writeFiles(a.edits);
    final String? refused = await _refusedAfterWrite(s, a, before);
    if (refused != null) {
      _writeFiles(before);
      return Left<String, String>(refused);
    }
    final String sha = await _commitAmendment(s, a);
    plan = Plan.load(ws, topic);
    chain = plan.chain(chainNumber);
    return Right<String, String>(sha);
  }

  Future<String?> _refusedAfterWrite(
    Step s,
    Amendment a,
    Map<String, String> before,
  ) async {
    final String? broken = _checkFailure(await checker.issues());
    if (broken != null) {
      return broken;
    }
    final Map<String, List<String>> added = _addedDeps(s, a, before);
    return added.isEmpty ? null : _applyDeps(s, added);
  }

  String? _invalidReason(Step s, Amendment a, Map<String, String> before) {
    final List<String> issues = amendmentIssues(plan, s, before, a.edits);
    return issues.isEmpty ? null : issues.join('; ');
  }

  static String? _checkFailure(List<String> failed) => failed.isEmpty
      ? null
      : 'plan-check failed after the amendment: '
            '${failed.take(5).join('; ')}';

  void _writeFiles(Map<String, String> files) => files.forEach(ws.write);

  Map<String, String> _snapshot(Step s, Amendment a) => <String, String>{
    for (final String p in a.edits.keys)
      if (amendmentPathIssues(plan, s, <String>[p]).isEmpty && ws.exists(p))
        p: ws.read(p),
  };

  Map<String, List<String>> _addedDeps(
    Step s,
    Amendment a,
    Map<String, String> before,
  ) => a.edits.containsKey(s.path)
      ? addedDeps(
          Step.parse(s.path, before[s.path]!),
          Step.parse(s.path, a.edits[s.path]!),
        )
      : const <String, List<String>>{};

  Future<String> _commitAmendment(Step s, Amendment a) => committer.commitPhase(
    subject: 'docs($topic): ${s.id} amend the spec',
    trailers: trailersFor('amend', step: s.id),
    scope: CommitScope(
      allowed: a.edits.containsKey,
      include: (Change c) => a.edits.containsKey(c.path),
    ),
    body: a.summary,
  );

  Future<String?> _applyDeps(Step s, Map<String, List<String>> added) async {
    final bool single = s.packages.length == 1;
    final Step d = Step(
      path: s.path,
      fields: <String, Object?>{
        'id': s.id,
        'packages': s.packages,
        'deps': single
            ? <String, List<String>?>{'add': added[s.packages.single]}
            : <String, Map<String, List<String>>>{
                for (final MapEntry<String, List<String>> e in added.entries)
                  e.key: <String, List<String>>{'add': e.value},
              },
      },
      body: '',
      issues: const <String>[],
    );
    try {
      await infra.run('pub add', () async {
        final Either<Failure, Unit> r = await DepsApplier(
          ws,
          sdk: sdk,
          host: host,
        ).apply(d);
        r.match(
          (Failure f) => throw GateError(f.message, transient: f.transient),
          (_) {},
        );
      });
    } on GateError catch (e) {
      return 'the amended deps: could not be applied: ${e.message}';
    }
    await dependencies.resolve('${s.id} amend');
    final List<String> dirs = dirsOf(ws, s);
    bool pubspecs(String p) =>
        p == 'pubspec.lock' || dirs.any((String x) => p == '$x/pubspec.yaml');
    await committer.commitPhase(
      subject: 'build${scopeOf(s)}: ${s.id} amended deps',
      trailers: trailersFor('deps', step: s.id),
      scope: CommitScope(
        allowed: pubspecs,
        include: (Change c) => pubspecs(c.path),
      ),
    );
    return null;
  }
}
