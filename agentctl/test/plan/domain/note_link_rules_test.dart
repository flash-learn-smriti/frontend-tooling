import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/note_link_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const String _kReq = 'docs/specs/topic/requirements.md';
const String _kPlan = 'docs/specs/topic/plan.md';
const String _kStep = 'docs/specs/topic/chains/01-a/01-01-a.md';

void main() {
  final Plan plan = planOf(<List<Step>>[]);
  final LinkedNote a3 = noteOf(name: 'a3_x', kind: 'behaviour', id: 'A3');
  final LinkedNote d1 = noteOf(name: 'd1_x', kind: 'decision', id: 'D1');

  group('note links', () {
    test('reports a link to a missing note in requirements.md, plan.md and '
        'a step body (A9)', () {
      const String link = '[[specs/topic/notes/missing]]';
      final List<String> issues = noteLinkIssues(
        plan,
        <LinkedNote>[],
        <String, String>{
          _kReq: 'see $link',
          _kPlan: 'see $link',
          _kStep: 'see $link',
        },
      );
      for (final String file in <String>[_kReq, _kPlan, _kStep]) {
        expect(issues, contains(contains('$file: $link resolves to no note')));
      }
      expect(issues, hasLength(3));
    });

    test('reports nothing for a link whose note exists, with a heading or '
        'an alias (A9)', () {
      final List<String> issues = noteLinkIssues(
        plan,
        <LinkedNote>[a3, d1],
        <String, String>{
          _kReq:
              '[[specs/topic/notes/a3_x#Facts]] and '
              r'[[specs/topic/notes/a3_x\|A3 — x]]',
          _kPlan: '[[specs/topic/notes/d1_x]]',
        },
      );
      expect(issues, isEmpty);
    });

    test("ignores a link to another spec's notes, a guide or the spec's "
        'own plan (A9)', () {
      final List<String> issues = noteLinkIssues(
        plan,
        <LinkedNote>[],
        <String, String>{
          _kReq: '[[specs/other/notes/a3_x]] [[testing]]',
          _kStep: '[[specs/topic/plan|plan]]',
        },
      );
      expect(issues, isEmpty);
    });
  });

  group('orphan notes', () {
    test('reports a behaviour note requirements.md does not link (A10)', () {
      final List<String> issues = noteLinkIssues(
        plan,
        <LinkedNote>[a3],
        <String, String>{
          _kReq: 'nothing',
          _kPlan: '[[specs/topic/notes/a3_x]]',
          _kStep: '[[specs/topic/notes/a3_x]]',
        },
      );
      expect(
        issues,
        contains(
          contains(
            'docs/specs/topic: notes/a3_x.md (A3) is linked from '
            'nowhere in requirements.md',
          ),
        ),
      );
      expect(issues, hasLength(1));
    });

    test('reports a decision note plan.md does not link, even when a step '
        'links it (A10)', () {
      final List<String> issues = noteLinkIssues(
        plan,
        <LinkedNote>[d1],
        <String, String>{
          _kReq: '[[specs/topic/notes/d1_x]]',
          _kPlan: 'nothing',
          _kStep: '[[specs/topic/notes/d1_x]]',
        },
      );
      expect(
        issues,
        contains(
          contains(
            'docs/specs/topic: notes/d1_x.md (D1) is linked from '
            'nowhere in plan.md',
          ),
        ),
      );
      expect(issues, hasLength(1));
    });

    test('reports nothing for an unlinked entity, component, rule or term '
        'note (A10)', () {
      final List<String> issues = noteLinkIssues(
        plan,
        <LinkedNote>[
          noteOf(name: 'e_x', kind: 'entity'),
          noteOf(name: 'c_x', kind: 'component'),
          noteOf(name: 'r_x', kind: 'rule'),
          noteOf(name: 't_x', kind: 'term'),
        ],
        <String, String>{_kReq: 'nothing', _kPlan: 'nothing'},
      );
      expect(issues, isEmpty);
    });
  });
}
