import 'dart:io';

import 'package:agentctl/src/chain/presentation/run/plan_checker.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/plan_builders.dart';
import '../../../support/run_unit.dart';

class _Configs implements ConfigFiles {
  _Configs(this.u);

  final RunUnit u;

  @override
  ConfigRepositoryInterface at(String path) =>
      ConfigRepository(path, files: u.files);
}

void main() {
  group('doneSteps', () {
    final Plan plan = planOf(<List<Step>>[
      <Step>[planStep(1, 1, 'demo'), planStep(1, 2, 'demo')],
      <Step>[planStep(2, 1, 'demo'), planStep(2, 2, 'demo')],
      <Step>[planStep(3, 1, 'demo')],
    ]);

    TrailerCommit commit(String step) => TrailerCommit(
      'abc',
      'c',
      <String, String>{'Topic': 'topic', 'Step': step},
    );

    test('doneSteps holds every step of a lower chain and every step with a commit (A11)', () {
      final Set<String> done = doneSteps(plan, 2, <TrailerCommit>[
        commit('02-01'),
        commit(''),
      ]);

      expect(done, <String>{'01-01', '01-02', '02-01'});
    });

    test('doneSteps leaves out unrun steps of this chain and of later chains (A11)', () {
      final Set<String> done = doneSteps(plan, 2, <TrailerCommit>[
        commit('02-01'),
      ]);

      expect(done, isNot(contains('02-02')));
      expect(done, isNot(contains('03-01')));
    });
  });

  group('issues', () {
    late RunUnit u;

    setUp(() {
      u = RunUnit();
      u.files
        ..write('/w/docs/specs/topic/plan.md', kPlan2)
        ..write('/w/docs/specs/topic/requirements.md', '# r\n')
        ..write(
          '/w/tool/agentctl/config.yaml',
          File('config.yaml').readAsStringSync(),
        );
    });

    PlanChecker checker() => PlanChecker(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      configFiles: _Configs(u),
      git: MockGitRepositoryInterface(),
    );

    test('a plan without problems on disk has no issue (A11)', () async {
      u
        ..seed(u.step('01-01'))
        ..seed(u.step('01-02'));

      expect(await checker().issues(), isEmpty);
    });

    test('a step file without ## Do gives its step issue (A11)', () async {
      u
        ..seed(u.step('01-01'))
        ..seed(
          u.step('01-02'),
          stepFile2(id: '01-02', body: '## Goal\n\nG.\n'),
        );

      final List<String> issues = await checker().issues();

      expect(issues, contains(contains('body has no "## Do" section')));
    });
  });
}
