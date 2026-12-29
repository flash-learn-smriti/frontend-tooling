import 'dart:math';

import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/old_entries.dart';
import 'package:test/test.dart';

const String _kFence = '```';

void main() {
  test("parses each bullet's id, its text after the dash and its "
      'continuation lines, with the line span (A1)', () {
    final String doc = <String>[
      '# Requirements',
      '',
      '- **A1** — Given a deck, when it opens,',
      '  then the cards show. ^a1',
      '',
      '- **A2** - Then it saves.',
      '',
      '* **A3**: Then it closes.',
    ].join('\n');

    expect(oldExamples(doc), const <OldEntry>[
      OldEntry(
        id: 'A1',
        text: 'Given a deck, when it opens,\nthen the cards show.',
        start: 2,
        end: 4,
      ),
      OldEntry(id: 'A2', text: 'Then it saves.', start: 5, end: 6),
      OldEntry(id: 'A3', text: 'Then it closes.', start: 7, end: 8),
    ]);
  });

  test('drops the continuation indent and a trailing block id (A1)', () {
    final String doc = <String>[
      '- **A1** — First line',
      '      deeply indented ^a1',
      '',
      '- **A2** — Single line ^a2',
    ].join('\n');

    final List<OldEntry> entries = oldExamples(doc);

    expect(entries.map((OldEntry e) => e.text), <String>[
      'First line\ndeeply indented',
      'Single line',
    ]);
    expect(entries.map((OldEntry e) => e.topic), <void>[null, null]);
  });

  test("keeps a struck-through bullet's ~~ markup in its text (A2)", () {
    final String doc = <String>[
      '- ~~**A5** — Given no id, when called~~',
      '  ~~once, stored~~',
    ].join('\n');

    expect(oldExamples(doc), const <OldEntry>[
      OldEntry(
        id: 'A5',
        text: '~~Given no id, when called~~\n~~once, stored~~',
        start: 0,
        end: 2,
      ),
    ]);
  });

  test('ends a bullet at a blank line, a heading or the next list item, '
      'and skips fenced code (A1)', () {
    final String doc = <String>[
      '- **A1** — Ends at a blank',
      '  line next',
      '',
      '- **A2** — Ends at a heading',
      '## Heading',
      '- **A3** — Ends at the next item',
      '- **A4** — Last one',
      '',
      _kFence,
      '- **A9** — inside a fence',
      _kFence,
      '- **A5** — After the fence',
    ].join('\n');

    expect(oldExamples(doc), const <OldEntry>[
      OldEntry(id: 'A1', text: 'Ends at a blank\nline next', start: 0, end: 2),
      OldEntry(id: 'A2', text: 'Ends at a heading', start: 3, end: 4),
      OldEntry(id: 'A3', text: 'Ends at the next item', start: 5, end: 6),
      OldEntry(id: 'A4', text: 'Last one', start: 6, end: 7),
      OldEntry(id: 'A5', text: 'After the fence', start: 11, end: 12),
    ]);
  });

  test('ignores bold ids inside prose and a backticked bullet quoted in '
      'a sentence (A1)', () {
    final String doc = <String>[
      'See **A1** for the details.',
      '',
      'A bullet looks like `- **A2** — text` in a spec.',
      '',
      '- **A3** — Real one',
    ].join('\n');

    expect(oldExamples(doc), const <OldEntry>[
      OldEntry(id: 'A3', text: 'Real one', start: 4, end: 5),
    ]);
  });

  test('over 200 seeded random documents finds every generated bullet '
      'once, in order, with its text (A1)', () {
    final Random random = Random(11);
    String words(int n) => List<String>.generate(
      n,
      (_) => String.fromCharCodes(
        List<int>.generate(
          1 + random.nextInt(6),
          (_) => 97 + random.nextInt(26),
        ),
      ),
    ).join(' ');

    for (int run = 0; run < 200; run++) {
      final List<String> lines = <String>[];
      final List<OldEntry> expected = <OldEntry>[];
      final int count = random.nextInt(6);
      int nextId = 1;
      for (int i = 0; i < count * 2; i++) {
        if (random.nextBool() || i == 0) {
          lines.add(words(1 + random.nextInt(5)));
        } else {
          final String id = 'A${nextId++}';
          final List<String> body = <String>[
            words(1 + random.nextInt(5)),
            for (int c = random.nextInt(3); c > 0; c--)
              words(1 + random.nextInt(5)),
          ];
          final int start = lines.length;
          lines.add('- **$id** — ${body.first}');
          for (final String extra in body.skip(1)) {
            lines.add('  $extra');
          }
          final bool blockId = random.nextBool();
          if (blockId) {
            lines[lines.length - 1] += ' ^${id.toLowerCase()}';
          }
          expected.add(
            OldEntry(
              id: id,
              text: body.join('\n'),
              start: start,
              end: lines.length,
            ),
          );
        }
        lines.add(random.nextBool() ? '' : '## ${words(2)}');
      }

      expect(oldExamples(lines.join('\n')), expected, reason: lines.join('\n'));
    }
  });

  test('a bullet whose continuation runs to the end of the document ends '
      'there (A1)', () {
    expect(oldExamples('- **A1** — one\n  two'), const <OldEntry>[
      OldEntry(id: 'A1', text: 'one\ntwo', start: 0, end: 2),
    ]);
  });

  test('a bullet ends at a code fence that follows its text directly (A1)', () {
    expect(oldExamples('- **A1** — one\n$_kFence'), const <OldEntry>[
      OldEntry(id: 'A1', text: 'one', start: 0, end: 1),
    ]);
  });

  test('a bullet with no dash after its id keeps the whole text (A1)', () {
    expect(oldExamples('- **A1** Plain text ^a1'), const <OldEntry>[
      OldEntry(id: 'A1', text: 'Plain text', start: 0, end: 1),
    ]);
  });
}
