import 'dart:math';

import 'package:agentctl/src/plan/domain/entities/old_entry.dart';
import 'package:agentctl/src/plan/domain/old_entries.dart';
import 'package:test/test.dart';

void main() {
  test("parses each row's id, raw topic cell and decision cell, with its "
      'line (A3)', () {
    const plan = '''
| # | Topic | Decision |
| --- | --- | --- |
| D1 | Scope | Only the command. *(planner)* |
| D2 | Links | Keep [[planning|guide]] and `a\\|b`. (user) |''';
    expect(oldDecisions(plan), const [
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

  test('unescapes an escaped pipe in the decision and keeps unescaped pipes '
      'inside wikilinks and backticks (A3)', () {
    final entries = oldDecisions(r'| D2 | T | x \| y [[a|b]] `c|d` |');
    expect(entries.single.text, 'x | y [[a|b]] `c|d`');
  });

  test('splits the topic at the first pipe outside wikilinks and '
      'backticks (A3)', () {
    final entries = oldDecisions(
      '| D1 | See `a|b` and [[x|y]] | the | rest |\n'
      r'| D2 | One \| two | text |',
    );
    expect(entries[0].topic, 'See `a|b` and [[x|y]]');
    expect(entries[0].text, 'the | rest');
    expect(entries[1].topic, r'One \| two');
    expect(entries[1].text, 'text');
  });

  test("keeps a struck-through row's ~~ in its topic and text (A2)", () {
    final entries = oldDecisions('| D1 | ~~Secret~~ | ~~text~~ |');
    expect(entries.single.id, 'D1');
    expect(entries.single.topic, '~~Secret~~');
    expect(entries.single.text, '~~text~~');
  });

  test('skips rows inside fenced code and rows of other tables (A3)', () {
    const plan = '''
| B1 | x | y |
```
| D1 | In | fence |
```
| D2 | Out | fence |''';
    final entries = oldDecisions(plan);
    expect(entries.map((e) => e.id), ['D2']);
    expect(entries.single.start, 4);
  });

  test('over 200 seeded random tables finds every generated row once, with '
      'its cells (A3)', () {
    final random = Random(13);
    const words = ['alpha', 'beta', 'gamma', 'delta'];
    String pick() => words[random.nextInt(words.length)];
    for (var run = 0; run < 200; run++) {
      final count = 1 + random.nextInt(5);
      final lines = ['| # | Topic | Decision |', '| --- | --- | --- |'];
      final expected = <OldEntry>[];
      for (var n = 1; n <= count; n++) {
        final topic = '${pick()} ${pick()}';
        final parts = <String>[];
        final unescaped = <String>[];
        for (var w = 0; w < 1 + random.nextInt(4); w++) {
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
}
