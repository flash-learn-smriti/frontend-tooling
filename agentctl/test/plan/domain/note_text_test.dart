import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/note_text.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

void main() {
  final LinkedNote a2 = noteOf(name: 'a2_x', id: 'A2', body: 'two');
  final LinkedNote a10 = noteOf(name: 'a10_x', id: 'A10', body: 'ten');
  final LinkedNote d1 = noteOf(name: 'd1_x', id: 'D1', body: 'one');
  final LinkedNote noId = noteOf(name: 'plain', body: 'plain');

  test('keeps only the notes whose id is wanted, by letter then number '
      '(A14)', () {
    final LinkedNote other = noteOf(name: 'a3_x', id: 'A3');
    final List<LinkedNote> got = notesWithIds(
      <LinkedNote>[d1, a10, other, a2],
      <String>{'D1', 'A10', 'A2'},
    );
    expect(
      got.map((LinkedNote n) => n.id),
      orderedEquals(<dynamic>['A2', 'A10', 'D1']),
    );
  });

  test('ignores an id no note declares and a note with no id (A14)', () {
    final List<LinkedNote> got = notesWithIds(
      <LinkedNote>[noId, a2],
      <String>{'A2', 'A99'},
    );
    expect(got.map((LinkedNote n) => n.id), orderedEquals(<dynamic>['A2']));
    expect(notesWithIds(<LinkedNote>[noId], <String>{'A99'}), isEmpty);
  });

  test('renders each note under its id and name with its body whole '
      '(A15)', () {
    const String body = 'first paragraph\n\n- item\n\n```\ncode\n```';
    final LinkedNote long = noteOf(name: 'a2_x', id: 'A2', body: body);
    expect(
      noteSections(<LinkedNote>[long, d1]),
      '### A2 · a2_x\n\n$body\n\n### D1 · d1_x\n\none',
    );
  });

  test('renders an empty string for no notes (A14)', () {
    expect(noteSections(const <LinkedNote>[]), '');
  });

  group('specPointer', () {
    final LinkedNote d2 = noteOf(name: 'd2_x', id: 'D2');
    final LinkedNote d3 = noteOf(name: 'd3_x', id: 'D3');
    final LinkedNote a3 = noteOf(name: 'a3_x', id: 'A3');
    final LinkedNote a4 = noteOf(name: 'a4_x', id: 'A4');
    final List<LinkedNote> all = <LinkedNote>[a4, d3, a3, d2];

    test('names the paths of the decision and behaviour notes the step '
        'cites at format 4 (A19)', () {
      final Step step = planStep(
        1,
        1,
        'tool/agentctl',
        decisions: <String>['D2'],
        cases: <String>['it works (A3)'],
      );
      final Plan plan = planOf(<List<Step>>[
        <Step>[step],
      ], format: 4);

      final String text = specPointer(plan, step, all, cited: <String>{'A3'});

      expect(text, contains('`${d2.path}`'));
      expect(text, contains('`${a3.path}`'));
      expect(text, isNot(contains(d3.path)));
      expect(text, isNot(contains(a4.path)));
      expect(text, contains('`${plan.requirements}`'));
      expect(text, contains('`${plan.dir}/plan.md`'));
      expect(text, contains('Read them for what the step file cites'));
    });

    test("names plan.md with the step's ids and requirements.md at format 3 "
        '(A19)', () {
      final Step step = planStep(
        1,
        1,
        'tool/agentctl',
        decisions: <String>['D1', 'D2'],
        cases: <String>['it works (A3)'],
      );
      final Plan plan = planOf(<List<Step>>[
        <Step>[step],
      ]);

      expect(
        specPointer(plan, step, all, cited: <String>{'A3'}),
        'Decisions: `${plan.dir}/plan.md` (this step: D1, D2). '
        'Requirements: `${plan.requirements}`. Read them for what the step '
        'file cites, not end to end.',
      );
    });

    test('names requirements.md and plan.md alone when the step cites '
        'nothing (A19)', () {
      final Step step = planStep(1, 1, 'tool/agentctl');
      final Plan v4 = planOf(<List<Step>>[
        <Step>[step],
      ], format: 4);
      final Plan v3 = planOf(<List<Step>>[
        <Step>[step],
      ]);

      final String text4 = specPointer(v4, step, all, cited: <String>{});
      expect(text4, contains('`${v4.requirements}`'));
      expect(text4, contains('`${v4.dir}/plan.md`'));
      expect(text4, isNot(contains('notes/')));
      expect(
        specPointer(v3, step, all, cited: <String>{}),
        'Decisions: `${v3.dir}/plan.md`. Requirements: `${v3.requirements}`. '
        'Read them for what the step file cites, not end to end.',
      );
    });
  });
}
