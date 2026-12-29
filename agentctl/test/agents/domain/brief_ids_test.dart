import 'package:agentctl/src/agents/domain/brief_ids.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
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

  test(
    'a decision id with no plan row is kept when a linked note has it (N1)',
    () {
      final Step step = planStep(
        1,
        1,
        'tool/agentctl',
        decisions: <String>['N1'],
      );
      const LinkedNote note = LinkedNote(
        path: 'notes/n.md',
        name: 'n',
        body: 'b',
        id: 'N1',
      );

      expect(
        briefIds(step, _kPlanDoc, _kRequirements, notes: <LinkedNote>[note]),
        equals(<String>{'N1'}),
        reason: 'N1',
      );
    },
  );

  test(
    'an acceptance id cited in the body is kept when a linked note has it (A7)',
    () {
      final Step step = planStep(
        1,
        1,
        'tool/agentctl',
        cases: <String>['first (A7)'],
      );
      const LinkedNote note = LinkedNote(
        path: 'notes/a.md',
        name: 'a',
        body: 'b',
        id: 'A7',
      );

      expect(
        briefIds(step, _kPlanDoc, _kRequirements, notes: <LinkedNote>[note]),
        equals(<String>{'A7'}),
        reason: 'A7',
      );
    },
  );

  test('a note without an id contributes no brief id (D9)', () {
    final Step step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: <String>['D9'],
    );
    const LinkedNote note = LinkedNote(
      path: 'notes/x.md',
      name: 'x',
      body: 'b',
    );

    expect(
      briefIds(step, _kPlanDoc, _kRequirements, notes: <LinkedNote>[note]),
      isEmpty,
      reason: 'D9',
    );
  });

  test('a decision row in bold still counts as a plan row (D4)', () {
    const String boldPlan =
        '| # | Topic | Decision |\n| --- | --- | --- |\n| **D4** | x | y |\n';
    final Step step = planStep(
      1,
      1,
      'tool/agentctl',
      decisions: <String>['D4'],
    );

    expect(
      briefIds(step, boldPlan, _kRequirements),
      equals(<String>{'D4'}),
      reason: 'D4',
    );
  });

  test('an asterisk bullet in requirements.md counts as an acceptance example (A2)', () {
    const String starred = '# req\n\n* **A2** — given a, then b.\n';
    final Step step = planStep(
      1,
      1,
      'tool/agentctl',
      cases: <String>['second (A2)'],
    );

    expect(
      briefIds(step, _kPlanDoc, starred).toList(),
      equals(<String>['A2']),
      reason: 'A2',
    );
  });

  test(
    'decision ids come before acceptance ids in the returned order (D1, A1)',
    () {
      final Step step = planStep(
        1,
        1,
        'tool/agentctl',
        decisions: <String>['D1'],
        cases: <String>['first (A1)'],
      );

      expect(
        briefIds(step, _kPlanDoc, _kRequirements).toList(),
        equals(<String>['D1', 'A1']),
        reason: 'order',
      );
    },
  );
}
