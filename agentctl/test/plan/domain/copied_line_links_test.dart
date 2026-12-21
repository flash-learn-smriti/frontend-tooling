import 'dart:math';

import 'package:agentctl/src/plan/domain/copied_line_links.dart';
import 'package:agentctl/src/plan/domain/copy_rules.dart';
import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const String _kLine =
    'The header holds the mode icon, Preview, Rename and Delete';
const String _kOther =
    'Another sentence that is long enough to be measured here.';
const String _kBare = 'Bare note line that is long enough to be copied around.';

void main() {
  group('linkCopiedLines', () {
    test("replaces a copied list line with the note's link, keeping its "
        'indent and marker (A4)', () {
      final LinkedNote note = noteOf(name: 'n', body: '# n\n\n$_kLine\n');
      expect(
        linkCopiedLines('  - $_kLine\n1. $_kLine\n* $_kLine', 't', <LinkedNote>[
          note,
        ]),
        '  - [[specs/t/notes/n|n]]\n'
        '1. [[specs/t/notes/n|n]]\n'
        '* [[specs/t/notes/n|n]]',
      );
    });

    test('labels an id note by heading with an em dash, another by heading, '
        'unheaded by name (A4)', () {
      final LinkedNote idNote = noteOf(
        name: 'a35_x',
        id: 'A35',
        body: '# A35 · Some title\n\n$_kLine\n',
      );
      final LinkedNote plain = noteOf(
        name: 'p',
        body: '# Plain title\n\n$_kOther\n',
      );
      final LinkedNote bare = noteOf(name: 'b', body: '$_kBare\n');
      expect(
        linkCopiedLines('$_kLine\n$_kOther\n$_kBare', 't', <LinkedNote>[
          idNote,
          plain,
          bare,
        ]),
        '[[specs/t/notes/a35_x|A35 — Some title]]\n'
        '[[specs/t/notes/p|Plain title]]\n'
        '[[specs/t/notes/b|b]]',
      );
    });

    test('matches a copy that differs only in spacing and list marker '
        '(A4)', () {
      final LinkedNote note = noteOf(name: 'n', body: '- $_kLine\n');
      final String spaced = _kLine.replaceAll(' ', '   ');
      expect(
        linkCopiedLines('    * $spaced  \n$_kLine', 't', <LinkedNote>[note]),
        '    * [[specs/t/notes/n|n]]\n[[specs/t/notes/n|n]]',
      );
    });

    test('leaves fenced code, headings and lines under 40 characters '
        'untouched (A4)', () {
      const String short = 'A short line under forty characters.';
      final LinkedNote note = noteOf(name: 'n', body: '$_kLine\n$short\n');
      const String body = '```\n$_kLine\n```\n# $_kLine\n$short\n- $short';
      expect(short.length, lessThan(40));
      expect(linkCopiedLines(body, 't', <LinkedNote>[note]), body);
      expect(
        linkCopiedLines('```\n$_kLine\n```\n$_kLine', 't', <LinkedNote>[note]),
        '```\n$_kLine\n```\n[[specs/t/notes/n|n]]',
      );
    });

    test('returns a body without copies unchanged (A6)', () {
      final LinkedNote note = noteOf(name: 'n', body: '$_kLine\n');
      const String body = 'Intro\n- $_kOther\n\n[[specs/t/notes/n|n]]\n';
      expect(linkCopiedLines(body, 't', <LinkedNote>[note]), body);
    });

    test('over 200 seeded random bodies copiedLineIssues of the result '
        'finds no copy (A4)', () {
      final Random random = Random(19);
      final List<String> noteLines = <String>[
        _kLine,
        _kOther,
        'Third prose line of the note, long enough to count here.',
      ];
      final List<LinkedNote> notes = <LinkedNote>[
        noteOf(name: 'x', body: '# X\n\n${noteLines.join('\n')}'),
      ];
      const List<String> markers = <String>['', '- ', '* ', '1. ', '  - '];
      for (int i = 0; i < 200; i++) {
        final List<String> lines = <String>[];
        final int count = 1 + random.nextInt(8);
        for (int j = 0; j < count; j++) {
          if (random.nextBool()) {
            final String copy = noteLines[random.nextInt(noteLines.length)];
            final String spaced = random.nextBool()
                ? copy.replaceAll(' ', '  ')
                : copy;
            lines.add('${markers[random.nextInt(markers.length)]}$spaced ');
          } else {
            lines.add('- Unrelated line number ${random.nextInt(99)} here.');
          }
        }
        final String result = linkCopiedLines(lines.join('\n'), 'x', notes);
        for (final String line in result.split('\n')) {
          expect(noteLines, isNot(contains(proseLine(line))));
        }
        expect(
          copiedLineIssues(planOf(<List<Step>>[]), notes, <String, String>{
            'x.md': result,
          }),
          isEmpty,
        );
      }
    });
  });
}
