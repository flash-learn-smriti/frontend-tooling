import 'dart:math';

import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/old_entries.dart';
import 'package:test/test.dart';

const _fence = '```';

void main() {
  test("parses each bullet's id, its text after the dash and its "
      'continuation lines, with the line span (A1)', () {
    final doc = [
      '# Requirements', // 0
      '', // 1
      '- **A1** — Given a deck, when it opens,', // 2
      '  then the cards show. ^a1', // 3
      '', // 4
      '- **A2** - Then it saves.', // 5
      '', // 6
      '* **A3**: Then it closes.', // 7
    ].join('\n');

    expect(oldExamples(doc), const [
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
    final doc = [
      '- **A1** — First line', // 0
      '      deeply indented ^a1', // 1
      '', // 2
      '- **A2** — Single line ^a2', // 3
    ].join('\n');

    final entries = oldExamples(doc);

    expect(entries.map((e) => e.text), [
      'First line\ndeeply indented',
      'Single line',
    ]);
    expect(entries.map((e) => e.topic), [null, null]);
  });

  test("keeps a struck-through bullet's ~~ markup in its text (A2)", () {
    final doc = [
      '- ~~**A5** — Given no id, when called~~', // 0
      '  ~~once, stored~~', // 1
    ].join('\n');

    expect(oldExamples(doc), const [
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
    final doc = [
      '- **A1** — Ends at a blank', // 0
      '  line next', // 1
      '', // 2
      '- **A2** — Ends at a heading', // 3
      '## Heading', // 4
      '- **A3** — Ends at the next item', // 5
      '- **A4** — Last one', // 6
      '', // 7
      _fence, // 8
      '- **A9** — inside a fence', // 9
      _fence, // 10
      '- **A5** — After the fence', // 11
    ].join('\n');

    expect(oldExamples(doc), const [
      OldEntry(id: 'A1', text: 'Ends at a blank\nline next', start: 0, end: 2),
      OldEntry(id: 'A2', text: 'Ends at a heading', start: 3, end: 4),
      OldEntry(id: 'A3', text: 'Ends at the next item', start: 5, end: 6),
      OldEntry(id: 'A4', text: 'Last one', start: 6, end: 7),
      OldEntry(id: 'A5', text: 'After the fence', start: 11, end: 12),
    ]);
  });

  test('ignores bold ids inside prose and a backticked bullet quoted in '
      'a sentence (A1)', () {
    final doc = [
      'See **A1** for the details.', // 0
      '', // 1
      'A bullet looks like `- **A2** — text` in a spec.', // 2
      '', // 3
      '- **A3** — Real one', // 4
    ].join('\n');

    expect(oldExamples(doc), const [
      OldEntry(id: 'A3', text: 'Real one', start: 4, end: 5),
    ]);
  });

  test('over 200 seeded random documents finds every generated bullet '
      'once, in order, with its text (A1)', () {
    final random = Random(11);
    String words(int n) => List.generate(
      n,
      (_) => String.fromCharCodes(
        List.generate(1 + random.nextInt(6), (_) => 97 + random.nextInt(26)),
      ),
    ).join(' ');

    for (var run = 0; run < 200; run++) {
      final lines = <String>[];
      final expected = <OldEntry>[];
      final count = random.nextInt(6);
      var nextId = 1;
      for (var i = 0; i < count * 2; i++) {
        if (random.nextBool() || i == 0) {
          // A prose line, set apart by the separator below.
          lines.add(words(1 + random.nextInt(5)));
        } else {
          final id = 'A${nextId++}';
          final body = [
            words(1 + random.nextInt(5)),
            for (var c = random.nextInt(3); c > 0; c--)
              words(1 + random.nextInt(5)),
          ];
          final start = lines.length;
          lines.add('- **$id** — ${body.first}');
          for (final extra in body.skip(1)) {
            lines.add('  $extra');
          }
          final blockId = random.nextBool();
          if (blockId) lines[lines.length - 1] += ' ^${id.toLowerCase()}';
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
}
