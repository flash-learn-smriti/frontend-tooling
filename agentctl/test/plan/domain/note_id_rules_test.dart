import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/note_id_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_rules.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

void main() {
  Workspace newWs() =>
      Workspace('/w', RecordingShell(), files: MemoryFileStore());

  group('note id rules', () {
    test('reports a decisions: id that no decision note of the spec declares '
        '(A7)', () {
      final Workspace ws = newWs();
      final Step step = planStep(
        1,
        1,
        'p',
        decisions: <String>['D22'],
        cases: <String>['x (A3)'],
      );
      writeStep(ws, step);
      final Plan plan = planOf(<List<Step>>[
        <Step>[step],
      ], format: 4);
      final List<String> issues = noteIdIssues(ws, plan, <LinkedNote>[
        noteOf(name: 'a3_x', kind: 'behaviour', id: 'A3'),
        noteOf(name: 'd1_x', kind: 'decision', id: 'D1'),
        noteOf(name: 'd22_x', kind: 'rule'),
      ]);
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains(
            '${step.path}: decision D22 has no note under '
            'specs/topic/notes/',
          ),
        ]),
      );
    });

    test('reports nothing for a decisions: id a decision note declares '
        '(A7)', () {
      final Workspace ws = newWs();
      final Step step = planStep(
        1,
        1,
        'p',
        decisions: <String>['D22'],
        cases: <String>['x (A3)'],
      );
      writeStep(ws, step);
      final Plan plan = planOf(<List<Step>>[
        <Step>[step],
      ], format: 4);
      final List<String> issues = noteIdIssues(ws, plan, <LinkedNote>[
        noteOf(name: 'a3_x', kind: 'behaviour', id: 'A3'),
        noteOf(name: 'd22_x', kind: 'decision', id: 'D22'),
      ]);
      expect(issues, isEmpty);
    });

    test('stepIssues stops reporting the plan.md decision message at format 4 '
        'and keeps it at format 3 (A7)', () {
      final Workspace ws = newWs();
      final Step step = planStep(1, 1, 'p', decisions: <String>['D1']);
      writeStep(ws, step);
      const String message = 'decision D1 is not in plan.md';
      final List<String> at3 = stepIssues(
        ws,
        planOf(<List<Step>>[
          <Step>[step],
        ]),
        step,
        expectedId: '01-01',
      );
      final List<String> at4 = stepIssues(
        ws,
        planOf(<List<Step>>[
          <Step>[step],
        ], format: 4),
        step,
        expectedId: '01-01',
      );
      expect(at3, contains(contains(message)));
      expect(at4, isNot(contains(contains(message))));
    });

    test('reports an id cited in a test case name that no behaviour note '
        'declares (A8)', () {
      final Workspace ws = newWs();
      final Step step = planStep(
        1,
        1,
        'p',
        decisions: <String>['D22'],
        cases: <String>['covers (A31)', 'covers (A3)'],
      );
      writeStep(ws, step);
      final Plan plan = planOf(<List<Step>>[
        <Step>[step],
      ], format: 4);
      final List<String> issues = noteIdIssues(ws, plan, <LinkedNote>[
        noteOf(name: 'a3_x', kind: 'behaviour', id: 'A3'),
        noteOf(name: 'd22_x', kind: 'decision', id: 'D22'),
      ]);
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains(
            '${step.path}: cites A31, which no behaviour note of this spec '
            'declares',
          ),
        ]),
      );
    });

    test('reports nothing for a cited id a behaviour note declares (A8)', () {
      final Workspace ws = newWs();
      final Step step = planStep(
        1,
        1,
        'p',
        decisions: <String>['D22'],
        cases: <String>['covers (A3)'],
      );
      writeStep(ws, step);
      final Plan plan = planOf(<List<Step>>[
        <Step>[step],
      ], format: 4);
      final List<String> issues = noteIdIssues(ws, plan, <LinkedNote>[
        noteOf(name: 'a3_x', kind: 'behaviour', id: 'A3'),
        noteOf(name: 'd22_x', kind: 'decision', id: 'D22'),
      ]);
      expect(issues, isEmpty);
    });

    test('reports decisions in declared order, then cited ids in ascending '
        'numeric order (A8)', () {
      final Workspace ws = newWs();
      final Step step = planStep(
        1,
        1,
        'p',
        decisions: <String>['D22', 'D3'],
        cases: <String>['covers (A31)', 'covers (A9)', 'covers (A4)'],
      );
      writeStep(ws, step);
      final Plan plan = planOf(<List<Step>>[
        <Step>[step],
      ], format: 4);
      final List<String> issues = noteIdIssues(ws, plan, <LinkedNote>[]);
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains('decision D22'),
          contains('decision D3'),
          contains('cites A4,'),
          contains('cites A9,'),
          contains('cites A31,'),
        ]),
      );
    });

    test('skips a step whose file does not exist (A8)', () {
      final Workspace ws = newWs();
      final Step written = planStep(1, 1, 'p', decisions: <String>['D1']);
      final Step missing = planStep(1, 2, 'q', decisions: <String>['D2']);
      writeStep(ws, written);
      final Plan plan = planOf(<List<Step>>[
        <Step>[written, missing],
      ], format: 4);
      final List<String> issues = noteIdIssues(ws, plan, <LinkedNote>[]);
      expect(issues, orderedEquals(<dynamic>[contains(written.path)]));
    });
  });
}
