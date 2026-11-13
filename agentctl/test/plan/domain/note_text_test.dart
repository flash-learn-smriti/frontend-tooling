import 'package:agentctl/src/plan/domain/note_text.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

void main() {
  final a2 = noteOf(name: 'a2_x', id: 'A2', body: 'two');
  final a10 = noteOf(name: 'a10_x', id: 'A10', body: 'ten');
  final d1 = noteOf(name: 'd1_x', id: 'D1', body: 'one');
  final noId = noteOf(name: 'plain', body: 'plain');

  test('keeps only the notes whose id is wanted, by letter then number '
      '(A14)', () {
    final other = noteOf(name: 'a3_x', id: 'A3');
    final got = notesWithIds([d1, a10, other, a2], {'D1', 'A10', 'A2'});
    expect(got.map((n) => n.id), orderedEquals(['A2', 'A10', 'D1']));
  });

  test('ignores an id no note declares and a note with no id (A14)', () {
    final got = notesWithIds([noId, a2], {'A2', 'A99'});
    expect(got.map((n) => n.id), orderedEquals(['A2']));
    expect(notesWithIds([noId], {'A99'}), isEmpty);
  });

  test('renders each note under its id and name with its body whole '
      '(A15)', () {
    final body = 'first paragraph\n\n- item\n\n```\ncode\n```';
    final long = noteOf(name: 'a2_x', id: 'A2', body: body);
    expect(
      noteSections([long, d1]),
      '### A2 · a2_x\n\n$body\n\n### D1 · d1_x\n\none',
    );
  });

  test('renders an empty string for no notes (A14)', () {
    expect(noteSections(const []), '');
  });

  group('specPointer', () {
    final d2 = noteOf(name: 'd2_x', id: 'D2');
    final d3 = noteOf(name: 'd3_x', id: 'D3');
    final a3 = noteOf(name: 'a3_x', id: 'A3');
    final a4 = noteOf(name: 'a4_x', id: 'A4');
    final all = [a4, d3, a3, d2];

    test('names the paths of the decision and behaviour notes the step '
        'cites at format 4 (A19)', () {
      final step = planStep(
        1,
        1,
        'tool/agentctl',
        decisions: ['D2'],
        cases: ['it works (A3)'],
      );
      final plan = planOf([
        [step],
      ], format: 4);

      final text = specPointer(plan, step, all, cited: {'A3'});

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
      final step = planStep(
        1,
        1,
        'tool/agentctl',
        decisions: ['D1', 'D2'],
        cases: ['it works (A3)'],
      );
      final plan = planOf([
        [step],
      ]);

      expect(
        specPointer(plan, step, all, cited: {'A3'}),
        'Decisions: `${plan.dir}/plan.md` (this step: D1, D2). '
        'Requirements: `${plan.requirements}`. Read them for what the step '
        'file cites, not end to end.',
      );
    });

    test('names requirements.md and plan.md alone when the step cites '
        'nothing (A19)', () {
      final step = planStep(1, 1, 'tool/agentctl');
      final v4 = planOf([
        [step],
      ], format: 4);
      final v3 = planOf([
        [step],
      ]);

      final text4 = specPointer(v4, step, all, cited: {});
      expect(text4, contains('`${v4.requirements}`'));
      expect(text4, contains('`${v4.dir}/plan.md`'));
      expect(text4, isNot(contains('notes/')));
      expect(
        specPointer(v3, step, all, cited: {}),
        'Decisions: `${v3.dir}/plan.md`. Requirements: `${v3.requirements}`. '
        'Read them for what the step file cites, not end to end.',
      );
    });
  });
}
