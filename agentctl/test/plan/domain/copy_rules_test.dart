import 'package:agentctl/src/plan/domain/copy_rules.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const _line = 'A note of a spec holds the text, and nothing else repeats it.';
const _short = 'A note of a spec holds its own line 39.';
const _reflowed =
    '  A note of a spec holds the text,   and nothing else repeats it. ';
const _req = 'docs/specs/topic/requirements.md';
const _planMd = 'docs/specs/topic/plan.md';
const _step = 'docs/specs/topic/chains/01-a/01-01-x.md';

String _issue(String file, String note, String quoted) =>
    '$file: a line of notes/$note.md is copied here; link the note instead: '
    '"$quoted"';

void main() {
  final plan = planOf([]);
  final note = noteOf(name: 'n', body: '# n\n\n$_line\n');

  group('copy rules', () {
    test("reports a line of a note's prose found in requirements.md, plan.md "
        'and a step body (A11)', () {
      final issues = copiedLineIssues(
        plan,
        [note],
        {_req: 'Intro\n$_line\n', _planMd: '$_line\n', _step: 'x\n$_line'},
      );
      expect(
        issues,
        orderedEquals([
          contains(_issue(_req, 'n', _line.substring(0, 60))),
          contains(_issue(_planMd, 'n', _line.substring(0, 60))),
          contains(_issue(_step, 'n', _line.substring(0, 60))),
        ]),
      );
    });

    test('ignores a line shorter than 40 characters (A11)', () {
      expect(_short.length, 39);
      final issues = copiedLineIssues(
        plan,
        [noteOf(name: 'n', body: '$_short\n')],
        {_req: '$_short\n'},
      );
      expect(issues, isEmpty);
    });

    test('ignores a line inside a fenced block, in the note or in the file '
        '(A11)', () {
      final fencedNote = noteOf(name: 'n', body: '```\n$_line\n```\n');
      expect(copiedLineIssues(plan, [fencedNote], {_req: '$_line\n'}), isEmpty);
      expect(
        copiedLineIssues(plan, [note], {_req: '```dart\n$_line\n```\n'}),
        isEmpty,
      );
    });

    test("ignores the note's headings and a line holding only a wikilink or a "
        'list marker (A11)', () {
      const heading = '# A heading that is long enough to be measured here';
      const link = '[[specs/topic/notes/some_long_note_name_here|its title]]';
      const marker = '- ';
      final issues = copiedLineIssues(
        plan,
        [noteOf(name: 'n', body: '$heading\n$link\n$marker\n- $link\n')],
        {_req: '$heading\n$link\n$marker\n- $link\n'},
      );
      expect(issues, isEmpty);
    });

    test('reports a copy that differs only in leading, trailing or repeated '
        'inner whitespace (A11)', () {
      final issues = copiedLineIssues(plan, [note], {_req: '$_reflowed\n'});
      expect(
        issues,
        orderedEquals([contains(_issue(_req, 'n', _line.substring(0, 60)))]),
      );
    });

    test("names the file, the note and the line's first 60 characters "
        '(A11)', () {
      final issues = copiedLineIssues(
        plan,
        [note],
        {_step: '- $_line\n$_line\n'},
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          '$_step: a line of notes/n.md is copied here; link the note '
          'instead: "${_line.substring(0, 60)}"',
        ),
      );
    });
  });
}
