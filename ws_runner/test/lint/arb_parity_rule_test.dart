import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kEn = 'packages/a/lib/l10n/a_en.arb';
const String _kBn = 'packages/a/lib/l10n/a_bn.arb';

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    ArbParityRule(),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  group('ArbParityRule', () {
    test('has its id and guide', () {
      final ArbParityRule rule = ArbParityRule();
      expect(rule.id, 'smriti/arb-parity');
      expect(rule.guide, 'docs/guides/localization.md#Lint rules');
      expect(rule.crossFile, isTrue);
    });

    test('passes a pair with the same keys and placeholders', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "@@locale": "en",\n  "hello": "Hi {name}",\n  "@hello": {}\n}\n',
          _kBn: '{\n  "@@locale": "bn",\n  "hello": "হ্যালো {name}"\n}\n',
        }),
        isEmpty,
      );
    });

    test('flags a key missing from bn on the en file at its key line', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "@@locale": "en",\n  "a": "A",\n  "b": "B"\n}\n',
          _kBn: '{\n  "@@locale": "bn",\n  "a": "ক"\n}\n',
        }),
        <String>['$_kEn:4 "b" is missing from $_kBn'],
      );
    });

    test('flags a key missing from en on the bn file at its key line', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "a": "A"\n}\n',
          _kBn: '{\n  "a": "ক",\n  "extra": "খ"\n}\n',
        }),
        <String>['$_kBn:3 "extra" is not in $_kEn'],
      );
    });

    test('flags differing placeholder names on the bn file with both sets', () {
      final List<String> out = _run(<String, String>{
        _kEn: '{\n  "a": "A",\n  "greet": "Hi {name} {age}"\n}\n',
        _kBn: '{\n  "a": "ক",\n  "greet": "হ্যালো {name}"\n}\n',
      });
      expect(out, hasLength(1));
      expect(out.single, startsWith('$_kBn:3 '));
      expect(out.single, contains('age'));
      expect(out.single, contains('name'));
    });

    test('compares placeholder sets, not order or repetition', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "g": "{a} and {b} and {a}"\n}\n',
          _kBn: '{\n  "g": "{b} ও {a}"\n}\n',
        }),
        isEmpty,
      );
    });

    test('reads placeholders from plural messages and nested braces', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "n": "{count, plural, =0{none} one{{count} deck} other{{count} decks}}"\n}\n',
          _kBn: '{\n  "n": "{count, plural, =0{কিছু নেই} other{{count} টি}}"\n}\n',
        }),
        isEmpty,
      );
    });

    test('does not treat ICU branch bodies as placeholders', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "n": "{count, plural, one{deck} other{decks}}"\n}\n',
          _kBn: '{\n  "n": "{count, plural, other{ডেক}}"\n}\n',
        }),
        isEmpty,
      );
    });

    test('flags a plural placeholder missing in bn', () {
      final List<String> out = _run(<String, String>{
        _kEn: '{\n  "n": "{count, plural, other{{count} decks}}"\n}\n',
        _kBn: '{\n  "n": "ডেক"\n}\n',
      });
      expect(out, hasLength(1));
      expect(out.single, startsWith('$_kBn:2 '));
    });

    test('flags an en file with no sibling bn file at line 1', () {
      final List<String> out = _run(<String, String>{
        _kEn: '{\n  "a": "A"\n}\n',
      });
      expect(out, hasLength(1));
      expect(out.single, startsWith('$_kEn:1 '));
      expect(out.single, contains(_kBn));
    });

    test('flags a bn file with no sibling en file at line 1', () {
      final List<String> out = _run(<String, String>{
        _kBn: '{\n  "a": "ক"\n}\n',
      });
      expect(out, hasLength(1));
      expect(out.single, startsWith('$_kBn:1 '));
    });

    test('reports invalid JSON at line 1', () {
      final List<String> out = _run(<String, String>{
        _kEn: '{ not json',
        _kBn: '{\n  "a": "ক"\n}\n',
      });
      expect(out, <String>['$_kEn:1 not a JSON object']);
    });

    test('reports a non-object JSON root at line 1', () {
      final List<String> out = _run(<String, String>{
        _kEn: '[1, 2]',
        _kBn: '{\n  "a": "ক"\n}\n',
      });
      expect(out, <String>['$_kEn:1 not a JSON object']);
    });

    test('ignores @@locale and @key metadata as keys', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "@@locale": "en",\n  "a": "A",\n  "@a": {"description": "d"}\n}\n',
          _kBn: '{\n  "@@locale": "bn",\n  "a": "ক"\n}\n',
        }),
        isEmpty,
      );
    });

    test('ignores files not ending in _en.arb or _bn.arb', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/a_fr.arb': '{ not json',
          'packages/a/lib/l10n/app.arb': '{\n  "a": "A"\n}\n',
        }),
        isEmpty,
      );
    });

    test('pairs files per directory and prefix', () {
      const String enB = 'packages/b/lib/l10n/b_en.arb';
      const String bnB = 'packages/b/lib/l10n/b_bn.arb';
      expect(
        _run(<String, String>{
          _kEn: '{\n  "a": "A"\n}\n',
          _kBn: '{\n  "a": "ক"\n}\n',
          enB: '{\n  "x": "X"\n}\n',
          bnB: '{\n  "y": "Y"\n}\n',
        }),
        <String>[
          '$bnB:2 "y" is not in $enB',
          '$enB:2 "x" is missing from $bnB',
        ],
      );
    });

    test('uses line 1 for a key not found by the key-line pattern', () {
      expect(
        _run(<String, String>{
          _kEn: '{"a": "A", "b": "B"}',
          _kBn: '{"a": "ক"}',
        }),
        <String>['$_kEn:1 "b" is missing from $_kBn'],
      );
    });

    test('reports invalid JSON in the bn file and nothing for the en file', () {
      expect(
        _run(<String, String>{_kEn: '{\n  "a": "A"\n}\n', _kBn: '{ not json'}),
        <String>['$_kBn:1 not a JSON object'],
      );
    });

    test('compares placeholders only on the bn file', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "g": "{a}"\n}\n',
          _kBn: '{\n  "g": "{b}"\n}\n',
        }),
        <String>[
          '$_kBn:2 "g" placeholders differ: $_kEn has {a}, this file has {b}',
        ],
      );
    });

    test('shows an empty placeholder set as {}', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "g": "Hi"\n}\n',
          _kBn: '{\n  "g": "হ্যালো {x}"\n}\n',
        }),
        <String>[
          '$_kBn:2 "g" placeholders differ: $_kEn has {}, this file has {x}',
        ],
      );
    });

    test('passes a pair where neither message has placeholders', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "g": "Hi"\n}\n',
          _kBn: '{\n  "g": "হ্যালো"\n}\n',
        }),
        isEmpty,
      );
    });

    test('reports missing keys in en file order', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "z": "Z",\n  "a": "A"\n}\n',
          _kBn: '{\n  "@@locale": "bn"\n}\n',
        }),
        <String>[
          '$_kEn:2 "z" is missing from $_kBn',
          '$_kEn:3 "a" is missing from $_kBn',
        ],
      );
    });

    test('reports a missing key and a placeholder difference together', () {
      expect(
        _run(<String, String>{
          _kEn: '{\n  "a": "A {x}",\n  "b": "B"\n}\n',
          _kBn: '{\n  "a": "ক {y}"\n}\n',
        }),
        <String>[
          '$_kBn:2 "a" placeholders differ: $_kEn has {x}, this file has {y}',
          '$_kEn:3 "b" is missing from $_kBn',
        ],
      );
    });
  });
}
