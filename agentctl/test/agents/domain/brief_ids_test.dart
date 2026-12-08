import 'package:agentctl/src/agents/domain/brief_ids.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const String _kPlanDoc =
    '# plan\n\n| # | Topic | Decision |\n| --- | --- | --- |\n'
    '| D1 | x | y |\n'
    '| D2 | p | q |\n'
    '| D3 | r | s |\n';

const String _kRequirements = '# req\n\n- **A1** — given a, then b.\n';

void main() {
  test(
    'a cited acceptance id missing from requirements.md is left out (A1)',
    () {
      final Step step = planStep(
        1,
        1,
        'tool/agentctl',
        cases: <String>['first (A1)', 'second (A2)'],
      );

      expect(
        briefIds(step, _kPlanDoc, _kRequirements),
        equals(<String>{'A1'}),
        reason: 'A1',
      );
    },
  );

  test(
    "a step naming decisions D1 and D3 gets their plan.md rows' ids (D1, D3)",
    () {
      final Step step = planStep(
        1,
        1,
        'tool/agentctl',
        decisions: <String>['D1', 'D3'],
      );

      expect(
        briefIds(step, _kPlanDoc, _kRequirements),
        equals(<String>{'D1', 'D3'}),
        reason: 'D1',
      );
    },
  );

  test('a decision id with no row in plan.md is left out (D1)', () {
    final Step step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: <String>['D9'],
    );

    expect(briefIds(step, _kPlanDoc, _kRequirements), isEmpty, reason: 'D1');
  });

  test('a step citing no decision and no acceptance example has an empty brief id set (setup)', () {
    final Step step = planStep(1, 1, 'tool/agentctl');

    expect(briefIds(step, _kPlanDoc, _kRequirements), isEmpty, reason: 'setup');
  });
}
