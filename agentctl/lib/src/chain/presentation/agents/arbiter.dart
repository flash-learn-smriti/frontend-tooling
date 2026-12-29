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

// quality-ignore: dependency-fan-out — Arbiter rules on test disputes and diagnoses gate failures, so it needs the workspace, git, agent launcher and gate runner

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

  static String agentReport(AgentOutcome? o) {
    final List<String> said = <String>[
      for (final (String label, String key) in <(String, String)>[
        ('Summary', 'summary'),
        ('Notes', 'notes'),
      ])
        if (o?.structured?[key] case final String text when text.isNotEmpty)
          '**$label:** $text',
    ];
    return said.isEmpty
        ? ''
        : '### What the last agent reported\n\n${said.join('\n\n')}';
  }

  Future<String> workSoFar(String key, {int cap = 12000}) async {
    final String stat = await git.out(<String>[
      'diff',
      '--stat',
      'HEAD',
    ]).orThrow();
    final List<String> untracked = <String>[
      for (final String f in (await git.out(<String>[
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
    final ({List<String> cut, String text}) capped = capDiff(
      await git.out(<String>[
        'diff',
        '--src-prefix=a/',
        '--dst-prefix=b/',
        'HEAD',
      ]).orThrow(),
      cap,
    );
    return sections(<(String, String)>[
      (
        'Work so far',
        'Earlier attempts at `$key` left these changes, uncommitted. Start '
            'from them.',
      ),
      ('Changed files', fenced(stat)),
      ('New files', untracked.map((String f) => '- `$f`').join('\n')),
      ('Diff', fenced(capped.text, 'diff')),
      if (capped.cut.isNotEmpty)
        (
          '',
          'The diff is cut at $cap characters. Not shown:\n'
              '${capped.cut.map((String f) => '- `$f`').join('\n')}\n'
              'Read only those, with `git diff HEAD -- <file>`.',
        ),
    ]);
  }

  Future<Map<String, Object?>> arbitrate(
    Step s,
    Map<String, Object?> dispute,
  ) async {
    final List<String> owned = <String>[
      for (final TestSpec t in s.tests) t.file,
    ];
    final String named = '${dispute['test_file'] ?? ''}';
    final GateOutcome run = await gateRunner.runGate(
      GateCall.tests(owned.contains(named) ? <String>[named] : owned).toArgs(),
      key: '${s.id}/green/arbiter',
    );
    final StepBrief ctx = stepContext(
      ws,
      plan,
      s,
      role('arbiter'),
      budgets: budgets,
    );
    final AgentOutcome o = await agents.runFixed(
      key: '${s.id}/green/arbiter',
      role: role('arbiter'),
      inlined: ctx.inlined,
      brief: sections(<(String, String)>[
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

  Future<Map<String, Object?>> arbitrateGate(
    Step s,
    Map<String, Object?> dispute, {
    required String phase,
    required List<String> gate,
  }) async {
    final String key = '${s.id}/$phase/arbiter';
    final GateOutcome run = await gateRunner.runGate(gate, key: key);
    final StepBrief ctx = stepContext(
      ws,
      plan,
      s,
      role('arbiter'),
      budgets: budgets,
    );
    final AgentOutcome o = await agents.runFixed(
      key: key,
      role: role('arbiter'),
      inlined: ctx.inlined,
      brief: sections(<(String, String)>[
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
        (
          'Verdicts',
          phase == 'polish'
              ? 'Besides `implementer_wrong`, rule `defer` when the diagnostic '
                    "comes from code frozen by the step's tests or a later "
                    "step's work: set `rule`, `file` and `reason`."
              : '',
        ),
        ('Ground rules', groundRules(worktree: ws.root, writes: false)),
        ('', ctx.text),
      ]),
    );
    log('  arbiter: ${o.structured!['verdict']}');
    return o.structured!;
  }

  Future<String> diagnose(String key, List<GateOutcome> failures) async {
    final AgentOutcome o = await agents.runFixed(
      key: '$key/diagnosis',
      role: role('diagnostician'),
      brief: sections(<(String, String)>[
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
