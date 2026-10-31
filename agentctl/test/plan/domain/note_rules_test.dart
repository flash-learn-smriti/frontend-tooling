import 'package:agentctl/src/plan/domain/note_rules.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const _dir = 'docs/specs/topic/notes/';

void main() {
  final plan = planOf([]);

  group('note rules', () {
    test('reports a kind outside the six, naming all of them (A4)', () {
      final issues = noteIssues(plan, [noteOf(name: 'x', kind: 'decison')]);
      expect(
        issues,
        orderedEquals([
          contains(
            '${_dir}x.md: kind must be one of behaviour, component, decision, '
            'entity, rule, term',
          ),
        ]),
      );
    });

    test('reports a note without the spec-note tag and one whose topic is '
        "another spec's (A4)", () {
      final issues = noteIssues(plan, [
        noteOf(name: 'a', kind: 'term', specNote: false),
        noteOf(name: 'b', kind: 'term', topic: 'other'),
        noteOf(name: 'c', kind: 'term', topic: null),
      ]);
      expect(
        issues,
        orderedEquals([
          contains('${_dir}a.md: tags: must hold spec-note'),
          contains('${_dir}b.md: topic: must be topic'),
          contains('${_dir}c.md: topic: must be topic'),
        ]),
      );
    });

    test('reports a behaviour note with no id and a decision note whose id is '
        'not D and digits (A5)', () {
      final issues = noteIssues(plan, [
        noteOf(name: 'b', kind: 'behaviour'),
        noteOf(name: 'd', kind: 'decision', id: 'X2'),
      ]);
      expect(
        issues,
        orderedEquals([
          contains('${_dir}b.md: kind: behaviour needs id: A<n>'),
          contains('${_dir}d.md: kind: decision needs id: D<n>'),
        ]),
      );
    });

    test('reports an id on an entity, component, rule or term note (A5)', () {
      final issues = noteIssues(plan, [
        noteOf(name: 'e', kind: 'entity', id: 'A9'),
        noteOf(name: 'c', kind: 'component', id: 'A1'),
        noteOf(name: 'r', kind: 'rule', id: 'D1'),
        noteOf(name: 't', kind: 'term', id: 'A2'),
      ]);
      expect(
        issues,
        orderedEquals([
          for (final n in ['e', 'c', 'r', 't'])
            contains(
              '$_dir$n.md: id: is only for a behaviour or a decision note',
            ),
        ]),
      );
    });

    test('reports two notes of the spec declaring the same id, naming both '
        'paths (A6)', () {
      final issues = noteIssues(plan, [
        noteOf(name: 'a1_x', kind: 'behaviour', id: 'A1'),
        noteOf(name: 'a1_y', kind: 'behaviour', id: 'A1'),
      ]);
      expect(
        issues,
        orderedEquals([
          contains(
            'docs/specs/topic: id A1 is declared by ${_dir}a1_x.md and '
            '${_dir}a1_y.md',
          ),
        ]),
      );
    });

    test('reports nothing for a well-formed behaviour, decision and term note '
        '(A4, A5, A6)', () {
      final issues = noteIssues(plan, [
        noteOf(name: 'b', kind: 'behaviour', id: 'A1'),
        noteOf(name: 'd', kind: 'decision', id: 'D1'),
        noteOf(name: 't', kind: 'term'),
      ]);
      expect(issues, isEmpty);
    });
  });
}
