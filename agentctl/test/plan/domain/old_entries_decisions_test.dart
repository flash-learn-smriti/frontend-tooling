import 'dart:math';

import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/old_entries.dart';
import 'package:test/test.dart';

void main() {
  test("parses each row's id, raw topic cell and decision cell, with its "
      'line (A3)', () {
    const String plan = r'''
| # | Topic | Decision |
| --- | --- | --- |
| D1 | Scope | Only the command. *(planner)* |
| D2 | Links | Keep [[planning|guide]] and `a\|b`. (user) |''';
    expect(oldDecisions(plan), const <OldEntry>[
      OldEntry(
        id: 'D1',
        topic: 'Scope',
        text: 'Only the command. *(planner)*',
        start: 2,
        end: 3,
      ),
      OldEntry(
        id: 'D2',
        topic: 'Links',
        text: 'Keep [[planning|guide]] and `a|b`. (user)',
        start: 3,
        end: 4,
      ),
    ]);
  });

  test('unescapes an escaped pipe in a decision and keeps pipes '
      'inside wikilinks and backticks (A3)', () {
    final List<OldEntry> entries = oldDecisions(
      r'| D2 | T | x \| y [[a|b]] `c|d` |',
    );
    expect(entries.single.text, 'x | y [[a|b]] `c|d`');
  });

  test('splits the topic at the first pipe outside wikilinks and '
      'backticks (A3)', () {
    final List<OldEntry> entries = oldDecisions(
      '| D1 | See `a|b` and [[x|y]] | the | rest |\n'
      r'| D2 | One \| two | text |',
    );
    expect(entries[0].topic, 'See `a|b` and [[x|y]]');
    expect(entries[0].text, 'the | rest');
    expect(entries[1].topic, r'One \| two');
    expect(entries[1].text, 'text');
  });

  test("keeps a struck-through row's ~~ in its topic and text (A2)", () {
    final List<OldEntry> entries = oldDecisions(
      '| D1 | ~~Secret~~ | ~~text~~ |',
    );
    expect(entries.single.id, 'D1');
    expect(entries.single.topic, '~~Secret~~');
    expect(entries.single.text, '~~text~~');
  });

  test('skips rows inside fenced code and rows of other tables (A3)', () {
    const String plan = '''
| B1 | x | y |
```
| D1 | In | fence |
```
| D2 | Out | fence |''';
    final List<OldEntry> entries = oldDecisions(plan);
    expect(entries.map((OldEntry e) => e.id), <String>['D2']);
    expect(entries.single.start, 4);
  });

  test('over 200 seeded random tables finds every generated row once, with '
      'its cells (A3)', () {
    final Random random = Random(13);
    const List<String> words = <String>['alpha', 'beta', 'gamma', 'delta'];
    String pick() => words[random.nextInt(words.length)];
    for (int run = 0; run < 200; run++) {
      final int count = 1 + random.nextInt(5);
      final List<String> lines = <String>[
        '| # | Topic | Decision |',
        '| --- | --- | --- |',
      ];
      final List<OldEntry> expected = <OldEntry>[];
      for (int n = 1; n <= count; n++) {
        final String topic = '${pick()} ${pick()}';
        final List<String> parts = <String>[];
        final List<String> unescaped = <String>[];
        final int wordCount = 1 + random.nextInt(4);
        for (int w = 0; w < wordCount; w++) {
          switch (random.nextInt(3)) {
            case 0:
              parts.add(pick());
              unescaped.add(parts.last);
            case 1:
              parts.add('[[${pick()}|${pick()}]]');
              unescaped.add(parts.last);
            default:
              parts.add(r'a\|b');
              unescaped.add('a|b');
          }
        }
        expected.add(
          OldEntry(
            id: 'D$n',
            topic: topic,
            text: unescaped.join(' '),
            start: lines.length,
            end: lines.length + 1,
          ),
        );
        lines.add('| D$n | $topic | ${parts.join(' ')} |');
      }
      expect(oldDecisions(lines.join('\n')), expected);
    }
  });

  test(
    'an unclosed backtick or wikilink does not hide the pipe after it (A3)',
    () {
      final List<OldEntry> entries = oldDecisions(
        '| D1 | `a|b | text |\n'
        '| D2 | [[a|b | x |',
      );
      expect(entries[0].topic, '`a');
      expect(entries[0].text, 'b | text');
      expect(entries[1].topic, '[[a');
      expect(entries[1].text, 'b | x');
    },
  );

  test(
    'a row with no pipe after the topic keeps the rest as the topic (A3)',
    () {
      final List<OldEntry> entries = oldDecisions('| D1 | topic only');
      expect(entries.single.topic, 'topic only');
      expect(entries.single.text, '');
    },
  );

  test('a row with no closing pipe keeps everything after the topic (A3)', () {
    final List<OldEntry> entries = oldDecisions('| D1 | Topic | the decision');
    expect(entries.single.topic, 'Topic');
    expect(entries.single.text, 'the decision');
  });

  test('a backslash not before a pipe is kept as written (A3)', () {
    final List<OldEntry> entries = oldDecisions(r'| D1 | a\b | t |');
    expect(entries.single.topic, r'a\b');
    expect(entries.single.text, 't');
  });
}
