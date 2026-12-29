import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/note_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const String _kDir = 'docs/specs/topic/notes/';

void main() {
  final Plan plan = planOf(<List<Step>>[]);

  group('note rules', () {
    test('reports a kind outside the six, naming all of them (A4)', () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'x', kind: 'decison'),
      ]);
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains(
            '${_kDir}x.md: kind must be one of behaviour, component, decision, '
            'entity, rule, term',
          ),
        ]),
      );
    });

    test('reports a note without the spec-note tag and one whose topic is '
        "another spec's (A4)", () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'a', kind: 'term', specNote: false),
        noteOf(name: 'b', kind: 'term', topic: 'other'),
        noteOf(name: 'c', kind: 'term', topic: null),
      ]);
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains('${_kDir}a.md: tags: must hold spec-note'),
          contains('${_kDir}b.md: topic: must be topic'),
          contains('${_kDir}c.md: topic: must be topic'),
        ]),
      );
    });

    test('reports a behaviour note with no id and a decision note whose id is '
        'not D and digits (A5)', () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'b', kind: 'behaviour'),
        noteOf(name: 'd', kind: 'decision', id: 'X2'),
      ]);
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains('${_kDir}b.md: kind: behaviour needs id: A<n>'),
          contains('${_kDir}d.md: kind: decision needs id: D<n>'),
        ]),
      );
    });

    test('reports an id on an entity, component, rule or term note (A5)', () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'e', kind: 'entity', id: 'A9'),
        noteOf(name: 'c', kind: 'component', id: 'A1'),
        noteOf(name: 'r', kind: 'rule', id: 'D1'),
        noteOf(name: 't', kind: 'term', id: 'A2'),
      ]);
      expect(
        issues,
        orderedEquals(<dynamic>[
          for (final String n in <String>['e', 'c', 'r', 't'])
            contains(
              '$_kDir$n.md: id: is only for a behaviour or a decision note',
            ),
        ]),
      );
    });

    test('reports two notes of the spec declaring the same id, naming both '
        'paths (A6)', () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'a1_x', kind: 'behaviour', id: 'A1'),
        noteOf(name: 'a1_y', kind: 'behaviour', id: 'A1'),
      ]);
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains(
            'docs/specs/topic: id A1 is declared by ${_kDir}a1_x.md and '
            '${_kDir}a1_y.md',
          ),
        ]),
      );
    });

    test('reports nothing for a well-formed behaviour, decision and term note '
        '(A4, A5, A6)', () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'b', kind: 'behaviour', id: 'A1'),
        noteOf(name: 'd', kind: 'decision', id: 'D1'),
        noteOf(name: 't', kind: 'term'),
      ]);
      expect(issues, isEmpty);
    });

    test('reports a note with no kind, and also an id it may not carry', () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'n', id: 'A1'),
      ]);
      expect(
        issues,
        equals(<String>[
          '${_kDir}n.md: kind must be one of behaviour, component, decision, entity, rule, term',
          '${_kDir}n.md: id: is only for a behaviour or a decision note',
        ]),
      );
    });

    test('reports a behaviour note whose id is a decision id (A5)', () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'b', kind: 'behaviour', id: 'D1'),
      ]);
      expect(
        issues,
        equals(<String>['${_kDir}b.md: kind: behaviour needs id: A<n>']),
      );
    });

    test('names every path declaring a repeated id, sorted, with "and" before '
        'the last (A6)', () {
      final List<String> issues = noteIssues(plan, <LinkedNote>[
        noteOf(name: 'c1', kind: 'behaviour', id: 'A1'),
        noteOf(name: 'a1', kind: 'behaviour', id: 'A1'),
        noteOf(name: 'b1', kind: 'behaviour', id: 'A1'),
      ]);
      expect(
        issues,
        equals(<String>[
          'docs/specs/topic: id A1 is declared by ${_kDir}a1.md, ${_kDir}b1.md and ${_kDir}c1.md',
        ]),
      );
    });
  });
}
