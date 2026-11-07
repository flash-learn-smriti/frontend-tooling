import 'dart:convert';

import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// Settles a test dispute and diagnoses a failed ladder, and builds the
/// notes an attempt after a failed one starts from.
@LazySingleton(scope: 'run')
class Arbiter with RunAccess {
  Arbiter({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.git,
    required this.agents,
    required this.gateRunner,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final GitRepositoryInterface git;
  final AgentLauncher agents;
  final GateRunner gateRunner;

  /// What an agent said it did and found, for a halt report: the gate's JSON
  /// shows what failed, and the agent often says why in plain words.
  static String agentReport(AgentOutcome? o) {
    final said = [
      for (final (label, key) in [('Summary', 'summary'), ('Notes', 'notes')])
        if (o?.structured?[key] case final String text when text.isNotEmpty)
          '**$label:** $text',
    ];
    return said.isEmpty
        ? ''
        : '### What the last agent reported\n\n${said.join('\n\n')}';
  }

  /// The step's uncommitted changes, for an attempt after a failed one: the
  /// diff against the last phase commit and the new files, capped.
  Future<String> workSoFar(String key, {int cap = 12000}) async {
    final stat = await git.out(['diff', '--stat', 'HEAD']).orThrow();
    final untracked = [
      for (final f in (await git.out([
        'ls-files',
        '--others',
        '--exclude-standard',
      ]).orThrow()).split('\n'))
        if (f.trim().isNotEmpty && !f.startsWith('.agent/')) f.trim(),
    ];
    if (stat.trim().isEmpty && untracked.isEmpty) {
      return '## Work so far\n\nNothing: earlier attempts at `$key` left no '
          'uncommitted change.';
    }
    final capped = capDiff(
      await git.out([
        'diff',
        '--src-prefix=a/',
        '--dst-prefix=b/',
        'HEAD',
      ]).orThrow(),
      cap,
    );
    return sections([
      (
        'Work so far',
        'Earlier attempts at `$key` left these changes, uncommitted. Start '
            'from them.',
      ),
      ('Changed files', fenced(stat)),
      ('New files', untracked.map((f) => '- `$f`').join('\n')),
      ('Diff', fenced(capped.text, 'diff')),
      if (capped.cut.isNotEmpty)
        (
          '',
          'The diff is cut at $cap characters. Not shown:\n'
              '${capped.cut.map((f) => '- `$f`').join('\n')}\n'
              'Read only those, with `git diff HEAD -- <file>`.',
        ),
    ]);
  }

  Future<Map<String, Object?>> arbitrate(
    Step s,
    Map<String, Object?> dispute,
  ) async {
    // The arbiter cannot run tests: what the disputed one does now comes
    // from the orchestrator's own run.
    final owned = [for (final t in s.tests) t.file];
    final named = '${dispute['test_file'] ?? ''}';
    final run = await gateRunner.runGate(
      GateCall.tests(owned.contains(named) ? [named] : owned).toArgs(),
      key: '${s.id}/green/arbiter',
    );
    final ctx = stepContext(ws, plan, s, role('arbiter'), budgets: budgets);
    final o = await agents.runFixed(
      key: '${s.id}/green/arbiter',
      role: role('arbiter'),
      inlined: ctx.inlined,
      brief: sections([
        (
          '',
          'You are the **arbiter** for a test dispute in step ${s.id} of '
              '**$topic**, chain $tag.',
        ),
        (
          'The dispute',
          fenced(const JsonEncoder.withIndent('  ').convert(dispute), 'json'),
        ),
        (
          'What the disputed test does now',
          fenced(
            const JsonEncoder.withIndent('  ')
                .convert(run.json..remove('gate')),
            'json',
          ),
        ),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('', ctx.text),
      ]),
    );
    log('  arbiter: ${o.structured!['verdict']}');
    return o.structured!;
  }

  /// Rules [dispute] of [phase]'s gate ([gate], its argv) from the spec and
  /// that gate's result, run now.
  Future<Map<String, Object?>> arbitrateGate(
    Step s,
    Map<String, Object?> dispute, {
    required String phase,
    required List<String> gate,
  }) async {
    final key = '${s.id}/$phase/arbiter';
    final run = await gateRunner.runGate(gate, key: key);
    final ctx = stepContext(ws, plan, s, role('arbiter'), budgets: budgets);
    final o = await agents.runFixed(
      key: key,
      role: role('arbiter'),
      inlined: ctx.inlined,
      brief: sections([
        (
          '',
          'You are the **arbiter** for a dispute of the $phase gate in step '
              '${s.id} of **$topic**, chain $tag. The agent says the gate '
              "can't honestly pass.",
        ),
        (
          'The dispute',
          fenced(const JsonEncoder.withIndent('  ').convert(dispute), 'json'),
        ),
        (
          'What the gate reports now',
          fenced(
            const JsonEncoder.withIndent('  ')
                .convert(run.json..remove('gate')),
            'json',
          ),
        ),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('', ctx.text),
      ]),
    );
    log('  arbiter: ${o.structured!['verdict']}');
    return o.structured!;
  }

  /// The last rung's reviewer notes: a read-only Opus diagnosis of the
  /// rungs before it.
  Future<String> diagnose(String key, List<GateOutcome> failures) async {
    final o = await agents.runFixed(
      key: '$key/diagnosis',
      role: role('diagnostician'),
      brief: sections([
        (
          '',
          'Four agents failed to get the `$key` gate of chain $tag of '
              '**$topic** green. Diagnose why, from the gate results below and '
              'the current worktree (`git diff`, the code, the tests). Return '
              'concrete notes for the final attempt: the root cause, what to '
              'change where, and what earlier attempts got wrong.',
        ),
        ('Gate failures', failuresSection(failures)),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
      ]),
    );
    return '${o.structured!['notes']}';
  }
}
