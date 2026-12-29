import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kBn = 'packages/a/lib/l10n/a_bn.arb';

String _arb(Map<String, String> messages) {
  final List<String> entries = <String>[
    for (final MapEntry<String, String> e in messages.entries)
      '  "${e.key}": ${e.value}',
  ];
  return '{\n${entries.join(',\n')}\n}\n';
}

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    const ArbBnScriptRule(),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

List<String> _runBn(Map<String, String> messages) =>
    _run(<String, String>{_kBn: _arb(messages)});

void main() {
  group('ArbBnScriptRule workspace', () {
    test('a lone bn ARB target does not read the workspace', () {
      int reads = 0;
      LintEngine(<LintRule>[const ArbBnScriptRule()]).run(
        <String, String>{
          _kBn: _arb(<String, String>{'"a"': '"x"'}),
        },
        workspace: () {
          reads++;
          return <String, String>{};
        },
      );
      expect(reads, 0);
    });
  });

  group('ArbBnScriptRule', () {
    test('has its id and guide', () {
      const ArbBnScriptRule rule = ArbBnScriptRule();
      expect(rule.id, 'smriti/arb-bn-script');
      expect(rule.guide, 'docs/guides/localization.md#Lint rules');
      expect(rule.crossFile, isFalse);
    });

    test('skips a Latin bn value whose key is on the allowlist', () {
      expect(arbBnScriptAllowlist, contains('sessionsBrowserChrome'));
      expect(
        _runBn(<String, String>{'sessionsBrowserChrome': '"Chrome"'}),
        isEmpty,
      );
    });

    test('flags a bn value written in Latin script', () {
      expect(_runBn(<String, String>{'title': '"Decks"'}), <String>[
        '$_kBn:2 "title" bn text has no Bengali script',
      ]);
    });

    test('reports the line of the offending key', () {
      expect(
        _runBn(<String, String>{
          'ok': '"ডেক"',
          'alsoOk': '"কার্ড"',
          'bad': '"Cards"',
        }),
        <String>['$_kBn:4 "bad" bn text has no Bengali script'],
      );
    });

    test('flags every offending key with its own line', () {
      expect(
        _runBn(<String, String>{
          'first': '"One"',
          'fine': '"এক"',
          'second': '"Two"',
        }),
        <String>[
          '$_kBn:2 "first" bn text has no Bengali script',
          '$_kBn:4 "second" bn text has no Bengali script',
        ],
      );
    });

    test('passes a Bengali value', () {
      expect(_runBn(<String, String>{'title': '"ডেক"'}), isEmpty);
    });

    test('passes a value mixing Bengali and Latin text', () {
      expect(
        _runBn(<String, String>{'title': '"স্মৃতি Smriti অ্যাপ"'}),
        isEmpty,
      );
    });

    test('passes a value of digits and punctuation only', () {
      expect(_runBn(<String, String>{'ratio': '"123 / 45% - (6)"'}), isEmpty);
    });

    test('passes an empty value', () {
      expect(_runBn(<String, String>{'blank': '""'}), isEmpty);
    });

    test('passes a value made only of simple placeholders', () {
      expect(
        _runBn(<String, String>{'pair': '"{count} {total_items}"'}),
        isEmpty,
      );
    });

    test('ignores whitespace and underscores inside simple placeholders', () {
      expect(
        _runBn(<String, String>{'pair': '"{ count } { _name }"'}),
        isEmpty,
      );
    });

    test('does not count placeholder names as Latin text', () {
      expect(_runBn(<String, String>{'n': '"{count} টি ডেক"'}), isEmpty);
    });

    test('flags Latin text around placeholders', () {
      expect(_runBn(<String, String>{'n': '"{count} decks"'}), <String>[
        '$_kBn:2 "n" bn text has no Bengali script',
      ]);
    });

    test('passes a plural whose branches are Bengali', () {
      expect(
        _runBn(<String, String>{
          'n': '"{count, plural, =0{কোনো ডেক নেই} one{{count} টি ডেক} other{{count} টি ডেক}}"',
        }),
        isEmpty,
      );
    });

    test('does not count the plural head or selectors as Latin text', () {
      expect(
        _runBn(<String, String>{
          'n': '"{count, plural, =0{০} one{১} other{২}}"',
        }),
        isEmpty,
      );
    });

    test('flags a plural whose branches are Latin', () {
      expect(
        _runBn(<String, String>{
          'n': '"{count, plural, one{deck} other{decks}}"',
        }),
        <String>['$_kBn:2 "n" bn text has no Bengali script'],
      );
    });

    test('passes a select whose branches are Bengali', () {
      expect(
        _runBn(<String, String>{
          'who': '"{gender, select, male{পুরুষ} other{অন্য}}"',
        }),
        isEmpty,
      );
    });

    test('flags a select whose branches are Latin', () {
      expect(
        _runBn(<String, String>{
          'who': '"{gender, select, male{he} other{they}}"',
        }),
        <String>['$_kBn:2 "who" bn text has no Bengali script'],
      );
    });

    test('flags other Latin letters such as accented ones', () {
      expect(_runBn(<String, String>{'cafe': '"café"'}), <String>[
        '$_kBn:2 "cafe" bn text has no Bengali script',
      ]);
    });

    test('does not treat @metadata entries as message keys', () {
      expect(
        _runBn(<String, String>{
          '@@locale': '"bn"',
          'title': '"ডেক"',
          '@title': '{"description": "The deck title"}',
        }),
        isEmpty,
      );
    });

    test('checks only _bn.arb files', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/a_en.arb': _arb(<String, String>{
            'title': '"Decks"',
          }),
        }),
        isEmpty,
      );
    });

    test('ignores files that are not arb files', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/a_bn.json': '{"title": "Decks"}',
          'packages/a/lib/x.dart': "const String s = 'Decks';\n",
        }),
        isEmpty,
      );
    });

    test('skips a file that is not valid JSON silently', () {
      expect(_run(<String, String>{_kBn: '{"title": "Decks"'}), isEmpty);
    });

    test('skips a file whose root is not an object silently', () {
      expect(_run(<String, String>{_kBn: '["Decks"]'}), isEmpty);
    });

    test('checks each package file separately', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/a_bn.arb': _arb(<String, String>{'ok': '"ডেক"'}),
          'packages/b/lib/l10n/b_bn.arb': _arb(<String, String>{
            'bad': '"Deck"',
          }),
        }),
        <String>[
          'packages/b/lib/l10n/b_bn.arb:2 "bad" bn text has no Bengali script',
        ],
      );
    });
  });
}
