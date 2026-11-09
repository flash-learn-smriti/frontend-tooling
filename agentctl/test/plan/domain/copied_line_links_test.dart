import 'dart:math';

import 'package:agentctl/src/plan/domain/copied_line_links.dart';
import 'package:agentctl/src/plan/domain/copy_rules.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';

const _line = 'The header holds the mode icon, Preview, Rename and Delete';
const _other = 'Another sentence that is long enough to be measured here.';
const _bare = 'Bare note line that is long enough to be copied around.';

void main() {
  group('linkCopiedLines', () {
    test("replaces a copied list line with the note's link, keeping its "
        'indent and marker (A4)', () {
      final note = noteOf(name: 'n', body: '# n\n\n$_line\n');
      expect(
        linkCopiedLines('  - $_line\n1. $_line\n* $_line', 't', [note]),
        '  - [[specs/t/notes/n|n]]\n'
        '1. [[specs/t/notes/n|n]]\n'
        '* [[specs/t/notes/n|n]]',
      );
    });

    test('labels an id note by its heading with an em dash, another by its '
        'heading, one without a heading by its name (A4)', () {
      final idNote = noteOf(
        name: 'a35_x',
        id: 'A35',
        body: '# A35 · Some title\n\n$_line\n',
      );
      final plain = noteOf(name: 'p', body: '# Plain title\n\n$_other\n');
      final bare = noteOf(name: 'b', body: '$_bare\n');
      expect(
        linkCopiedLines('$_line\n$_other\n$_bare', 't', [idNote, plain, bare]),
        '[[specs/t/notes/a35_x|A35 — Some title]]\n'
        '[[specs/t/notes/p|Plain title]]\n'
        '[[specs/t/notes/b|b]]',
      );
    });

    test('matches a copy that differs only in spacing and list marker '
        '(A4)', () {
      final note = noteOf(name: 'n', body: '- $_line\n');
      final spaced = _line.replaceAll(' ', '   ');
      expect(
        linkCopiedLines('    * $spaced  \n$_line', 't', [note]),
        '    * [[specs/t/notes/n|n]]\n[[specs/t/notes/n|n]]',
      );
    });

    test('leaves fenced code, headings and lines under 40 characters '
        'untouched (A4)', () {
      const short = 'A short line under forty characters.';
      final note = noteOf(name: 'n', body: '$_line\n$short\n');
      final body = '```\n$_line\n```\n# $_line\n$short\n- $short';
      expect(short.length, lessThan(40));
      expect(linkCopiedLines(body, 't', [note]), body);
      expect(
        linkCopiedLines('```\n$_line\n```\n$_line', 't', [note]),
        '```\n$_line\n```\n[[specs/t/notes/n|n]]',
      );
    });

    test('returns a body without copies unchanged (A6)', () {
      final note = noteOf(name: 'n', body: '$_line\n');
      final body = 'Intro\n- $_other\n\n[[specs/t/notes/n|n]]\n';
      expect(linkCopiedLines(body, 't', [note]), body);
    });

    test('over 200 seeded random bodies copiedLineIssues of the result '
        'finds no copy (A4)', () {
      final random = Random(19);
      final noteLines = [
        _line,
        _other,
        'Third prose line of the note, long enough to count here.',
      ];
      final notes = [noteOf(name: 'x', body: '# X\n\n${noteLines.join('\n')}')];
      const markers = ['', '- ', '* ', '1. ', '  - '];
      for (var i = 0; i < 200; i++) {
        final lines = <String>[];
        for (var j = 0; j < 1 + random.nextInt(8); j++) {
          if (random.nextBool()) {
            final copy = noteLines[random.nextInt(noteLines.length)];
            final spaced = random.nextBool()
                ? copy.replaceAll(' ', '  ')
                : copy;
            lines.add('${markers[random.nextInt(markers.length)]}$spaced ');
          } else {
            lines.add('- Unrelated line number ${random.nextInt(99)} here.');
          }
        }
        final result = linkCopiedLines(lines.join('\n'), 'x', notes);
        for (final line in result.split('\n')) {
          expect(noteLines, isNot(contains(proseLine(line))));
        }
        expect(copiedLineIssues(planOf([]), notes, {'x.md': result}), isEmpty);
      }
    });
  });
}
