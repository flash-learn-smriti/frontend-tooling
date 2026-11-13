import 'package:agentctl/src/plan/domain/note_link_rules.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const _req = 'docs/specs/topic/requirements.md';
const _plan = 'docs/specs/topic/plan.md';
const _step = 'docs/specs/topic/chains/01-a/01-01-a.md';

void main() {
  final plan = planOf([]);
  final a3 = noteOf(name: 'a3_x', kind: 'behaviour', id: 'A3');
  final d1 = noteOf(name: 'd1_x', kind: 'decision', id: 'D1');

  group('note links', () {
    test('reports a link to a missing note in requirements.md, plan.md and '
        'a step body (A9)', () {
      const link = '[[specs/topic/notes/missing]]';
      final issues = noteLinkIssues(plan, [], {
        _req: 'see $link',
        _plan: 'see $link',
        _step: 'see $link',
      });
      for (final file in [_req, _plan, _step]) {
        expect(issues, contains(contains('$file: $link resolves to no note')));
      }
      expect(issues, hasLength(3));
    });

    test('reports nothing for a link whose note exists, with a heading or '
        'an alias (A9)', () {
      final issues = noteLinkIssues(
        plan,
        [a3, d1],
        {
          _req:
              '[[specs/topic/notes/a3_x#Facts]] and '
              r'[[specs/topic/notes/a3_x\|A3 — x]]',
          _plan: '[[specs/topic/notes/d1_x]]',
        },
      );
      expect(issues, isEmpty);
    });

    test("ignores a link to another spec's notes, a guide or the spec's "
        'own plan (A9)', () {
      final issues = noteLinkIssues(plan, [], {
        _req: '[[specs/other/notes/a3_x]] [[testing]]',
        _step: '[[specs/topic/plan|plan]]',
      });
      expect(issues, isEmpty);
    });
  });

  group('orphan notes', () {
    test('reports a behaviour note requirements.md does not link (A10)', () {
      final issues = noteLinkIssues(
        plan,
        [a3],
        {
          _req: 'nothing',
          _plan: '[[specs/topic/notes/a3_x]]',
          _step: '[[specs/topic/notes/a3_x]]',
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
      final issues = noteLinkIssues(
        plan,
        [d1],
        {
          _req: '[[specs/topic/notes/d1_x]]',
          _plan: 'nothing',
          _step: '[[specs/topic/notes/d1_x]]',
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
      final issues = noteLinkIssues(
        plan,
        [
          noteOf(name: 'e_x', kind: 'entity'),
          noteOf(name: 'c_x', kind: 'component'),
          noteOf(name: 'r_x', kind: 'rule'),
          noteOf(name: 't_x', kind: 'term'),
        ],
        {_req: 'nothing', _plan: 'nothing'},
      );
      expect(issues, isEmpty);
    });
  });
}
