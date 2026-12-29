import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/plan_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../support/mocks.dart';
import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kDir = 'docs/specs/topic';
const String _kChainDir = 'docs/specs/topic/chains/01-a';

Workspace _newWs() =>
    Workspace('/w', RecordingShell(), files: MemoryFileStore());

ConfigRepositoryInterface _config() {
  final MockConfigRepositoryInterface config = MockConfigRepositoryInterface();
  when(config.forbidGlobal)
      .thenReturn(const Right<Failure, List<ForbidRule>>(<ForbidRule>[]));
  when(config.budgets).thenReturn(const Right<Failure, Budgets>(Budgets()));
  return config;
}

Step _humanStep(int n) => Step.parse(
  '$_kChainDir/01-0$n-a.md',
  '---\nid: 01-0$n\npackages: [demo]\nrunner: human\n---\n# x\n',
);

Step _agentStep(int n) => Step.parse(
  '$_kChainDir/01-0$n-a.md',
  '---\nid: 01-0$n\npackages: [demo]\n---\n# x\n',
);

Step _goalStep() => Step.parse(
  '$_kChainDir/01-01-a.md',
  '---\nid: 01-01\npackages: [demo]\ngoal: x\n---\n# x\n',
);

ConfigRepositoryInterface _badBudgets() {
  final ConfigRepositoryInterface config = _config();
  when(config.budgets).thenReturn(
    const Left<Failure, Budgets>(
      Failure.parse('tool/agentctl/config.yaml', 'budgets is not a map'),
    ),
  );
  return config;
}

void main() {
  group('planIssues', () {
    test('starts with the issues the plan already carries, then reports no '
        'chains', () {
      final Plan plan = Plan('topic', _kDir, <Chain>[], <String>{}, <String>[
        '$_kDir: bad header',
      ], format: 2);
      expect(
        planIssues(_newWs(), plan, config: _config()),
        equals(<String>['$_kDir: bad header', '$_kDir: no chains']),
      );
    });

    test('reports a format 1 plan that still has a plan.md', () {
      final Workspace ws = _newWs()..write('$_kDir/plan.md', '# plan\n');
      final Plan plan = planOf(<List<Step>>[], format: 1);
      expect(
        planIssues(ws, plan, config: _config()),
        equals(<String>[
          '$_kDir: no chains',
          '$_kDir/plan.md: format 1 plans are retired; set format: 2',
        ]),
      );
    });

    test('a format 1 plan without a plan.md is not reported as retired', () {
      final Plan plan = planOf(<List<Step>>[], format: 1);
      expect(
        planIssues(_newWs(), plan, config: _config()),
        equals(<String>['$_kDir: no chains']),
      );
    });

    test('numbers chains from 1 and reports an empty chain after the '
        'mismatch', () {
      final Plan plan = Plan(
        'topic',
        _kDir,
        <Chain>[Chain(2, _kChainDir, <Step>[])],
        <String>{},
        <String>[],
        format: 2,
      );
      expect(
        planIssues(_newWs(), plan, config: _config()),
        equals(<String>[
          '$_kChainDir: expected chain 1, found 02',
          '$_kChainDir: no steps',
        ]),
      );
    });

    test('reports a chain that mixes human and agent steps', () {
      final Plan plan = Plan(
        'topic',
        _kDir,
        <Chain>[
          Chain(1, _kChainDir, <Step>[_humanStep(1), _agentStep(2)]),
        ],
        <String>{},
        <String>[],
        format: 2,
      );
      expect(
        planIssues(_newWs(), plan, config: _config()),
        contains('$_kChainDir: mixes runner human and agent steps'),
      );
    });

    test('a chain of only human steps is not reported as mixed', () {
      final Plan plan = Plan(
        'topic',
        _kDir,
        <Chain>[
          Chain(1, _kChainDir, <Step>[_humanStep(1), _humanStep(2)]),
        ],
        <String>{},
        <String>[],
        format: 2,
      );
      expect(
        planIssues(_newWs(), plan, config: _config()),
        equals(<String>[
          'docs/specs/topic/chains/01-a/01-01-a.md: title is empty',
          'docs/specs/topic/chains/01-a/01-01-a.md: tdd must be one of strict|behaviour|none|characterize|refactor',
          'docs/specs/topic/chains/01-a/01-01-a.md: unknown package "demo"',
          'docs/specs/topic/chains/01-a/01-01-a.md: verify has no commands',
          'docs/specs/topic/chains/01-a/01-01-a.md: commit "" is not a conventional-commit subject',
          'docs/specs/topic/chains/01-a/01-01-a.md: tdd:  needs at least one tests entry',
          'docs/specs/topic/chains/01-a/01-01-a.md: body has no "## Goal" section',
          'docs/specs/topic/chains/01-a/01-01-a.md: body has no "## Do" section',
          'docs/specs/topic/chains/01-a/01-02-a.md: title is empty',
          'docs/specs/topic/chains/01-a/01-02-a.md: tdd must be one of strict|behaviour|none|characterize|refactor',
          'docs/specs/topic/chains/01-a/01-02-a.md: unknown package "demo"',
          'docs/specs/topic/chains/01-a/01-02-a.md: verify has no commands',
          'docs/specs/topic/chains/01-a/01-02-a.md: commit "" is not a conventional-commit subject',
          'docs/specs/topic/chains/01-a/01-02-a.md: tdd:  needs at least one tests entry',
          'docs/specs/topic/chains/01-a/01-02-a.md: body has no "## Goal" section',
          'docs/specs/topic/chains/01-a/01-02-a.md: body has no "## Do" section',
        ]),
      );
    });

    test('a forbid_global config failure is reported with its message', () {
      final ConfigRepositoryInterface config = _config();
      when(config.forbidGlobal).thenReturn(
        const Left<Failure, List<ForbidRule>>(
          Failure.parse('tool/agentctl/config.yaml', 'bad forbid_global'),
        ),
      );
      final Plan plan = planOf(<List<Step>>[], format: 2);
      expect(
        planIssues(_newWs(), plan, config: config),
        equals(<String>[
          '$_kDir: no chains',
          'tool/agentctl/config.yaml: bad forbid_global',
        ]),
      );
    });

    test('a format 3 plan reads its plan.md and adds nothing for an empty '
        'spec', () {
      final Workspace ws = _newWs()..write('$_kDir/plan.md', '# plan\n');
      final Plan plan = planOf(<List<Step>>[]);
      expect(
        planIssues(
          ws,
          plan,
          config: _config(),
          baselines: const <String, PackageBaseline>{},
        ),
        equals(<String>['$_kDir: no chains']),
      );
    });

    test('a format 2 agent step with goal: reports no goals after its step '
        'issues', () {
      final Plan plan = Plan(
        'topic',
        _kDir,
        <Chain>[
          Chain(1, _kChainDir, <Step>[_goalStep()]),
        ],
        <String>{},
        <String>[],
        format: 2,
      );
      expect(
        planIssues(_newWs(), plan, config: _config()),
        equals(<String>[
          'docs/specs/topic/chains/01-a/01-01-a.md: title is empty',
          'docs/specs/topic/chains/01-a/01-01-a.md: tdd must be one of strict|behaviour|none|characterize|refactor',
          'docs/specs/topic/chains/01-a/01-01-a.md: unknown package "demo"',
          'docs/specs/topic/chains/01-a/01-01-a.md: verify has no commands',
          'docs/specs/topic/chains/01-a/01-01-a.md: commit "" is not a conventional-commit subject',
          'docs/specs/topic/chains/01-a/01-01-a.md: tdd:  needs at least one tests entry',
          'docs/specs/topic/chains/01-a/01-01-a.md: body has no "## Goal" section',
          'docs/specs/topic/chains/01-a/01-01-a.md: body has no "## Do" section',
          'docs/specs/topic/chains/01-a/01-01-a.md: format 2 has no goals: drop goal:',
          'docs/specs/topic/chains/01-a/01-01-a.md: files: is empty: list the lib/ files the step creates or changes',
          'docs/specs/topic/chains/01-a/01-01-a.md: body has no "## Don\'t" section',
        ]),
      );
    });

    test('a bad budgets config throws for a measured agent step with no '
        'budgets:', () {
      final Plan plan = planOf(<List<Step>>[
        <Step>[_agentStep(1)],
      ]);
      expect(
        () => planIssues(_newWs(), plan, config: _badBudgets()),
        throwsA(isA<GateError>()),
      );
    });

    test('a bad budgets config is not read when budgets: is given', () {
      final Plan plan = planOf(<List<Step>>[
        <Step>[_agentStep(1)],
      ], format: 2);
      expect(
        () => planIssues(
          _newWs(),
          plan,
          budgets: const Budgets(),
          config: _badBudgets(),
        ),
        returnsNormally,
      );
    });

    test('a bad budgets config is not read for a step in done', () {
      final Plan plan = planOf(<List<Step>>[
        <Step>[_agentStep(1)],
      ], format: 2);
      expect(
        () => planIssues(
          _newWs(),
          plan,
          done: <String>{'01-01'},
          config: _badBudgets(),
        ),
        returnsNormally,
      );
    });

    test('a format 4 plan ends with the behaviour example no step covers', () {
      final Workspace ws = _newWs()
        ..write('$_kDir/plan.md', '# plan\n')
        ..write(
          '$_kDir/notes/a1_x.md',
          '---\ntags: [spec-note]\ntopic: topic\nkind: behaviour\nid: A1\n---\n'
              'Body.\n',
        );
      final Plan plan = planOf(<List<Step>>[], format: 4);
      expect(
        planIssues(
          ws,
          plan,
          config: _config(),
          baselines: const <String, PackageBaseline>{},
        ),
        equals(<String>[
          'docs/specs/topic: no chains',
          'docs/specs/topic: notes/a1_x.md (A1) is linked from nowhere in requirements.md',
          "docs/specs/topic: A1 has no boundary case; list one under a step's covers:",
        ]),
      );
    });

    test('a format 2 step with version: gives the legacy message', () {
      final Plan plan = planOf(<List<Step>>[
        <Step>[planStep(1, 1, 'demo', version: '0.2.0')],
      ], format: 2);
      expect(
        planIssues(_newWs(), plan, config: _config()),
        contains(
          '$_kChainDir/01-01-a.md: version: and deps: need format: 3 in plan.md',
        ),
      );
    });
  });
}
