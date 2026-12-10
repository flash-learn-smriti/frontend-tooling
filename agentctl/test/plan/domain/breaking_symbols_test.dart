import 'package:agentctl/src/plan/domain/breaking_symbols.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:test/test.dart';

const String _kPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

Step _step({
  String tdd = 'strict',
  String extra = '',
  String body = '# 01-01\n',
}) => Step.parse(
  _kPath,
  '---\nid: 01-01\npackages: [design]\ntdd: $tdd\n$extra---\n$body',
);

List<(String, BreakingOrigin)> _pairs(Step step) => <(String, BreakingOrigin)>[
  for (final BreakingSymbol s in breakingSymbols(step)) (s.name, s.origin),
];

const String _kDoSection =
    '# 01-01\n\n## Do\n\n'
    '- Delete `OldIntent`.\n'
    '- Remove `OldHelper` from the barrel.\n'
    '- Drop `LegacyDialog`.\n'
    '- Rename `OldName` to `NewName`.\n'
    '- Delete the old intent wiring.\n\n'
    "## Don't\n\n"
    '- Delete `KeptThing`.\n';

void main() {
  group('Do bullets', () {
    test('a Delete bullet yields the backticked identifier', () {
      final Step step = _step(
        body: '# 01-01\n\n## Do\n\n- Delete `OldIntent`.\n',
      );
      expect(_pairs(step), <(String, BreakingOrigin)>[
        ('OldIntent', BreakingOrigin.doBullet),
      ]);
    });

    test('Remove, Drop and Rename bullets yield their identifier', () {
      final Step step = _step(body: _kDoSection);
      expect(
        _pairs(step),
        // lint-allow: smriti/unordered-matchers — the Do bullets' order is not part of the contract
        unorderedEquals(<(String, BreakingOrigin)>[
          ('OldIntent', BreakingOrigin.doBullet),
          ('OldHelper', BreakingOrigin.doBullet),
          ('LegacyDialog', BreakingOrigin.doBullet),
          ('OldName', BreakingOrigin.doBullet),
        ]),
      );
    });

    test('a Rename yields the old name only, not the new one', () {
      final Step step = _step(
        body: '# 01-01\n\n## Do\n\n- Rename `OldName` to `NewName`.\n',
      );
      expect(_pairs(step).map(((String, BreakingOrigin) p) => p.$1), <String>[
        'OldName',
      ]);
    });

    test('bullets outside the Do section are ignored', () {
      final Step step = _step(
        body: "# 01-01\n\n## Don't\n\n- Delete `KeptThing`.\n",
      );
      expect(breakingSymbols(step), isEmpty);
    });

    test('a Delete bullet without a backticked identifier yields nothing', () {
      final Step step = _step(
        body: '# 01-01\n\n## Do\n\n- Delete the old intent wiring.\n',
      );
      expect(breakingSymbols(step), isEmpty);
    });
  });

  group('stubs', () {
    test('a stub re-declaring class X yields X with origin stubs', () {
      final Step step = _step(
        extra: 'stubs: |\n  class X {\n    X(this.id);\n  }\n',
      );
      expect(_pairs(step), <(String, BreakingOrigin)>[
        ('X', BreakingOrigin.stubs),
      ]);
    });

    test('a stub signature yields the function name with origin stubs', () {
      final Step step = _step(extra: 'stubs: |\n  int answer();\n');
      expect(_pairs(step), <(String, BreakingOrigin)>[
        ('answer', BreakingOrigin.stubs),
      ]);
    });
  });

  group('deletes list', () {
    test('a deletes symbol yields its name with origin doBullet', () {
      final Step step = _step(extra: 'deletes:\n  - OldThing\n');
      expect(_pairs(step), <(String, BreakingOrigin)>[
        ('OldThing', BreakingOrigin.doBullet),
      ]);
    });

    test('deletes paths yield nothing', () {
      final Step step = _step(
        extra: 'deletes:\n  - lib/src/shell.dart\n  - packages/design/a.dart\n',
      );
      expect(breakingSymbols(step), isEmpty);
    });

    test('deletes symbols are ignored when tdd is none', () {
      final Step step = _step(tdd: 'none', extra: 'deletes:\n  - OldThing\n');
      expect(breakingSymbols(step), isEmpty);
    });
  });

  group('removes list', () {
    test('an entry of removes: tests yields its name with origin removes', () {
      final Step step = _step(extra: 'removes:\n  tests: ["OldIntentCase"]\n');
      expect(_pairs(step), <(String, BreakingOrigin)>[
        ('OldIntentCase', BreakingOrigin.removes),
      ]);
    });
  });

  group('empty results', () {
    test('tdd: none yields nothing even with Do and stubs', () {
      final Step step = _step(
        tdd: 'none',
        extra: 'stubs: |\n  class X {}\nremoves:\n  tests: ["OldCase"]\n',
        body: _kDoSection,
      );
      expect(breakingSymbols(step), isEmpty);
    });

    test('a step without Do bullets, stubs or removes yields nothing', () {
      final Step step = _step(body: '# 01-01\n\n## Do\n\n- Add `Thing`.\n');
      expect(breakingSymbols(step), isEmpty);
    });
  });
}
