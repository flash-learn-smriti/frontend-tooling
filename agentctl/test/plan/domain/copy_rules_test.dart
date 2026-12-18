import 'package:agentctl/src/plan/domain/copy_rules.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const String _kLine =
    'A note of a spec holds the text, and nothing else repeats it.';
const String _kShort = 'A note of a spec holds its own line 39.';
const String _kReflowed =
    '  A note of a spec holds the text,   and nothing else repeats it. ';
const String _kReq = 'docs/specs/topic/requirements.md';
const String _kPlanMd = 'docs/specs/topic/plan.md';
const String _kStep = 'docs/specs/topic/chains/01-a/01-01-x.md';

String _issue(String file, String note, String quoted) =>
    '$file: a line of notes/$note.md is copied here; link the note instead: '
    '"$quoted"';

void main() {
  final Plan plan = planOf(<List<Step>>[]);
  final LinkedNote note = noteOf(name: 'n', body: '# n\n\n$_kLine\n');

  group('copy rules', () {
    test("reports a line of a note's prose found in requirements.md, plan.md "
        'and a step body (A11)', () {
      final List<String> issues = copiedLineIssues(
        plan,
        <LinkedNote>[note],
        <String, String>{
          _kReq: 'Intro\n$_kLine\n',
          _kPlanMd: '$_kLine\n',
          _kStep: 'x\n$_kLine',
        },
      );
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains(_issue(_kReq, 'n', _kLine.substring(0, 60))),
          contains(_issue(_kPlanMd, 'n', _kLine.substring(0, 60))),
          contains(_issue(_kStep, 'n', _kLine.substring(0, 60))),
        ]),
      );
    });

    test('ignores a line shorter than 40 characters (A11)', () {
      expect(_kShort.length, 39);
      final List<String> issues = copiedLineIssues(
        plan,
        <LinkedNote>[noteOf(name: 'n', body: '$_kShort\n')],
        <String, String>{_kReq: '$_kShort\n'},
      );
      expect(issues, isEmpty);
    });

    test('ignores a line inside a fenced block, in the note or in the file '
        '(A11)', () {
      final LinkedNote fencedNote = noteOf(
        name: 'n',
        body: '```\n$_kLine\n```\n',
      );
      expect(
        copiedLineIssues(
          plan,
          <LinkedNote>[fencedNote],
          <String, String>{_kReq: '$_kLine\n'},
        ),
        isEmpty,
      );
      expect(
        copiedLineIssues(
          plan,
          <LinkedNote>[note],
          <String, String>{_kReq: '```dart\n$_kLine\n```\n'},
        ),
        isEmpty,
      );
    });

    test("ignores the note's headings and a line holding only a wikilink or a "
        'list marker (A11)', () {
      const String heading =
          '# A heading that is long enough to be measured here';
      const String link =
          '[[specs/topic/notes/some_long_note_name_here|its title]]';
      const String marker = '- ';
      final List<String> issues = copiedLineIssues(
        plan,
        <LinkedNote>[
          noteOf(name: 'n', body: '$heading\n$link\n$marker\n- $link\n'),
        ],
        <String, String>{_kReq: '$heading\n$link\n$marker\n- $link\n'},
      );
      expect(issues, isEmpty);
    });

    test('reports a copy that differs only in leading, trailing or repeated '
        'inner whitespace (A11)', () {
      final List<String> issues = copiedLineIssues(
        plan,
        <LinkedNote>[note],
        <String, String>{_kReq: '$_kReflowed\n'},
      );
      expect(
        issues,
        orderedEquals(<dynamic>[
          contains(_issue(_kReq, 'n', _kLine.substring(0, 60))),
        ]),
      );
    });

    test("names the file, the note and the line's first 60 characters "
        '(A11)', () {
      final List<String> issues = copiedLineIssues(
        plan,
        <LinkedNote>[note],
        <String, String>{_kStep: '- $_kLine\n$_kLine\n'},
      );
      expect(issues, hasLength(1));
      expect(
        issues.single,
        contains(
          '$_kStep: a line of notes/n.md is copied here; link the note '
          'instead: "${_kLine.substring(0, 60)}"',
        ),
      );
    });
  });
}
