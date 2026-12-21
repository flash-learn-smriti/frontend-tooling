import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kArb = 'packages/a/lib/l10n/a_en.arb';

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    ArbUnusedRule(),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

String _msg(String key) => '"$key" is not referenced from any lib/ Dart file';

void main() {
  group('ArbUnusedRule', () {
    test('has its id and guide', () {
      final ArbUnusedRule rule = ArbUnusedRule();
      expect(rule.id, 'smriti/arb-unused');
      expect(rule.guide, 'docs/guides/localization.md#Lint rules');
      expect(rule.crossFile, isTrue);
    });

    test('reports only on en ARB paths', () {
      final ArbUnusedRule rule = ArbUnusedRule();
      expect(rule.reportsOn(_kArb), isTrue);
      expect(rule.reportsOn('packages/a/lib/x.dart'), isFalse);
      expect(rule.reportsOn('packages/a/lib/l10n/a_bn.arb'), isFalse);
    });

    test('a dart-only target does not read the workspace', () {
      int reads = 0;
      final List<LintViolation> out = LintEngine(<LintRule>[ArbUnusedRule()])
          .run(
            <String, String>{'packages/a/lib/x.dart': 'void f() {}\n'},
            workspace: () {
              reads++;
              return <String, String>{};
            },
          );
      expect(out, isEmpty);
      expect(reads, 0);
    });

    test('flags a key no Dart file references, at its key line', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "@@locale": "en",\n  "title": "Title",\n  "@title": {"description": "d"}\n}\n',
          'packages/a/lib/x.dart': 'void f() {}\n',
        }),
        <String>['$_kArb:3 ${_msg('title')}'],
      );
    });

    test('flags every unused key with its own line', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "one": "1",\n  "two": "2",\n  "three": "3"\n}\n',
          'packages/a/lib/x.dart': 'final x = l10n.two;\n',
        }),
        <String>['$_kArb:2 ${_msg('one')}', '$_kArb:4 ${_msg('three')}'],
      );
    });

    test('flags a key when there are no Dart sources at all', () {
      expect(_run(<String, String>{_kArb: '{\n  "title": "T"\n}\n'}), <String>[
        '$_kArb:2 ${_msg('title')}',
      ]);
    });

    test('passes a key used as l10n.key', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "title": "T"\n}\n',
          'packages/a/lib/x.dart': 'final t = l10n.title;\n',
        }),
        isEmpty,
      );
    });

    test('passes a key used as _l10n.key(...)', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "greet": "Hi {name}"\n}\n',
          'packages/a/lib/x.dart': "final t = _l10n.greet('x');\n",
        }),
        isEmpty,
      );
    });

    test('passes a key used as AppLocalizations.of(c)!.key', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "title": "T"\n}\n',
          'packages/a/lib/x.dart': 'final t = AppLocalizations.of(c)!.title;\n',
        }),
        isEmpty,
      );
    });

    test('counts a reference from another package lib', () {
      expect(
        _run(<String, String>{
          'packages/design/lib/l10n/design_en.arb':
              '{\n  "close": "Close"\n}\n',
          'packages/feature_x/lib/src/y.dart':
              'final t = context.l10n.close;\n',
        }),
        isEmpty,
      );
    });

    test('counts a reference from an app lib', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "title": "T"\n}\n',
          'apps/smriti/lib/app/x.dart': 'final t = l10n.title;\n',
        }),
        isEmpty,
      );
    });

    test('does not count a reference from a test file', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "title": "T"\n}\n',
          'packages/a/test/x_test.dart': 'void main() { l10n.title; }\n',
        }),
        <String>['$_kArb:2 ${_msg('title')}'],
      );
    });

    test('does not count a reference outside lib', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "title": "T"\n}\n',
          'packages/a/tool/x.dart': 'void main() { l10n.title; }\n',
        }),
        <String>['$_kArb:2 ${_msg('title')}'],
      );
    });

    test('does not treat a longer member name as a use', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "title": "T"\n}\n',
          'packages/a/lib/x.dart': 'final t = l10n.titleExtra;\n',
        }),
        <String>['$_kArb:2 ${_msg('title')}'],
      );
    });

    test('matches whole runs after any dot, with digits and underscores', () {
      expect(
        _run(<String, String>{
          _kArb:
              '{\n  "a1": "T",\n  "b_c": "T",\n  "pre": "T",\n  "end": "T",\n'
              '  "gone": "T",\n  "x.y": "T"\n}\n',
          'packages/a/lib/x.dart':
              'var q = l10n..a1; var r = o.b_c(); var s = o.prefix;\n'
              'var t = o.end',
        }),
        <String>[
          '$_kArb:4 ${_msg('pre')}',
          '$_kArb:6 ${_msg('gone')}',
          '$_kArb:7 ${_msg('x.y')}',
        ],
      );
    });

    test('a key used only in a second file is found', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "one": "T",\n  "two": "T"\n}\n',
          'packages/a/lib/x.dart': 'var a = l.one;\n',
          'packages/b/lib/y.dart': 'var b = l.two;\n',
        }),
        isEmpty,
      );
    });

    test('does not treat a bare identifier without a dot as a use', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "title": "T"\n}\n',
          'packages/a/lib/x.dart': 'final title = 1;\n',
        }),
        <String>['$_kArb:2 ${_msg('title')}'],
      );
    });

    test('skips @ metadata keys and @@locale', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "@@locale": "en",\n  "title": "T",\n  "@title": {"description": "d"}\n}\n',
          'packages/a/lib/x.dart': 'final t = l10n.title;\n',
        }),
        isEmpty,
      );
    });

    test('does not check bn ARB files', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/a_bn.arb': '{\n  "title": "শিরোনাম"\n}\n',
        }),
        isEmpty,
      );
    });

    test('ignores files that are not en or bn ARBs', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/other.arb': '{\n  "title": "T"\n}\n',
        }),
        isEmpty,
      );
    });

    test('skips an en ARB that is not valid JSON', () {
      expect(_run(<String, String>{_kArb: '{ not json'}), isEmpty);
    });

    test('skips an en ARB whose root is not an object', () {
      expect(_run(<String, String>{_kArb: '[1, 2]'}), isEmpty);
    });

    test('reports line 1 when the key line cannot be found', () {
      expect(_run(<String, String>{_kArb: '{"title": "T"}'}), <String>[
        '$_kArb:1 ${_msg('title')}',
      ]);
    });

    test('uses the first line matching the key', () {
      expect(
        _run(<String, String>{
          _kArb: '{\n  "@title": {"description": "x"},\n  "other": "o",\n  "title": "T"\n}\n',
          'packages/a/lib/x.dart': 'final t = l10n.other;\n',
        }),
        <String>['$_kArb:4 ${_msg('title')}'],
      );
    });

    test('checks each en ARB of the workspace', () {
      expect(
        _run(<String, String>{
          'packages/a/lib/l10n/a_en.arb': '{\n  "alpha": "A"\n}\n',
          'packages/b/lib/l10n/b_en.arb': '{\n  "beta": "B"\n}\n',
          'packages/b/lib/x.dart': 'final t = l10n.beta;\n',
        }),
        <String>['packages/a/lib/l10n/a_en.arb:2 ${_msg('alpha')}'],
      );
    });

    group('reference matching', () {
      String arb(String key) => '{\n  "$key": "T"\n}\n';

      test('a longer member sharing the prefix is not a use', () {
        expect(
          _run(<String, String>{
            _kArb: arb('title'),
            'packages/a/lib/x.dart': 'final t = l10n.titleText;\n',
          }),
          <String>['$_kArb:2 ${_msg('title')}'],
        );
      });

      test('a reference at the end of a file followed by a word in the next file is used', () {
        expect(
          _run(<String, String>{
            _kArb: arb('title'),
            'packages/a/lib/a.dart': 'final t = l10n.title',
            'packages/a/lib/b.dart': 'word();\n',
          }),
          isEmpty,
        );
      });

      for (final String tail in <String>[';', ')', ',', ' ', '(', '\n', '']) {
        test(
          '.title followed by ${tail.isEmpty ? 'EOF' : "'${tail.replaceAll('\n', r'\n')}'"} is used',
          () {
            expect(
              _run(<String, String>{
                _kArb: arb('title'),
                'packages/a/lib/x.dart': 'x.title$tail',
              }),
              isEmpty,
            );
          },
        );
      }

      test('an underscore-prefixed or digit-suffixed member is not a use', () {
        expect(
          _run(<String, String>{
            _kArb: arb('title'),
            'packages/a/lib/x.dart':
                'final a = _title; final b = x.title2; final c = x._title;\n',
          }),
          <String>['$_kArb:2 ${_msg('title')}'],
        );
      });

      test('a key starting with a digit and a key with underscores', () {
        expect(
          _run(<String, String>{
            _kArb: '{\n  "1st": "a",\n  "a_b2": "b",\n  "c": "c"\n}\n',
            'packages/a/lib/x.dart': 'l10n.1st; l10n.a_b2;\n',
          }),
          <String>['$_kArb:4 ${_msg('c')}'],
        );
      });

      test('a key with a hyphen uses the regex on the joined text', () {
        expect(
          _run(<String, String>{
            _kArb: '{\n  "a-b": "x",\n  "c-d": "y"\n}\n',
            'packages/a/lib/x.dart': 'l10n.a-b;\n',
          }),
          <String>['$_kArb:3 ${_msg('c-d')}'],
        );
      });

      test('a hyphen key still needs a word boundary after it', () {
        expect(
          _run(<String, String>{
            _kArb: '{\n  "a-b": "x"\n}\n',
            'packages/a/lib/x.dart': 'l10n.a-bc;\n',
          }),
          <String>['$_kArb:2 ${_msg('a-b')}'],
        );
      });

      test('a non-ASCII letter key uses the regex fallback', () {
        expect(
          _run(<String, String>{
            _kArb: '{\n  "naïve": "x",\n  "other": "y"\n}\n',
            'packages/a/lib/x.dart': 'l10n.naïve; l10n.other;\n',
          }),
          isEmpty,
        );
        expect(
          _run(<String, String>{
            _kArb: '{\n  "naïve": "x"\n}\n',
            'packages/a/lib/x.dart': 'l10n.na;\n',
          }),
          <String>['$_kArb:2 ${_msg('naïve')}'],
        );
      });

      test('mixed plain and non-plain keys in one file', () {
        expect(
          _run(<String, String>{
            _kArb: '{\n  "plain": "x",\n  "a-b": "y",\n  "gone": "z"\n}\n',
            'packages/a/lib/x.dart': 'l10n.plain; l10n.a-b;\n',
          }),
          <String>['$_kArb:4 ${_msg('gone')}'],
        );
      });

      test('references inside comments and strings still count', () {
        expect(
          _run(<String, String>{
            _kArb: '{\n  "one": "1",\n  "two": "2"\n}\n',
            'packages/a/lib/x.dart': "// see l10n.one\nfinal s = 'l10n.two';\n",
          }),
          isEmpty,
        );
      });

      test(
        'a test-only reference leaves the key unused alongside a lib one',
        () {
          expect(
            _run(<String, String>{
              _kArb: '{\n  "one": "1",\n  "two": "2"\n}\n',
              'packages/a/lib/x.dart': 'l10n.one;\n',
              'packages/a/test/x_test.dart': 'l10n.two;\n',
            }),
            <String>['$_kArb:3 ${_msg('two')}'],
          );
        },
      );

      test('an empty run after a dot adds nothing', () {
        expect(
          _run(<String, String>{
            _kArb: arb('title'),
            'packages/a/lib/x.dart': 'a. b; ...title;\n',
          }),
          isEmpty,
        );
      });

      test(
        'the workspace pool supplies references for a single en ARB target',
        () {
          final List<LintViolation> out =
              LintEngine(<LintRule>[ArbUnusedRule()]).run(
                <String, String>{_kArb: arb('title')},
                workspace: () => <String, String>{
                  'packages/a/lib/x.dart': 'l10n.title;\n',
                },
              );
          expect(out, isEmpty);
        },
      );
    });

    group('reuse', () {
      const String arbText = '{"foo":"Foo"}';
      Map<String, String> files(String dart) => <String, String>{
        _kArb: arbText,
        'packages/a/lib/x.dart': dart,
      };

      test('a second run on the same engine matches a fresh run', () {
        final LintEngine engine = LintEngine(<LintRule>[ArbUnusedRule()]);
        List<String> fmt(List<LintViolation> v) => <String>[
          for (final LintViolation e in v) '${e.path}:${e.line} ${e.message}',
        ];
        expect(fmt(engine.run(files('l.foo'))), isEmpty);
        expect(fmt(engine.run(files('1'))), _run(files('1')));
        expect(_run(files('1')), <String>['$_kArb:1 ${_msg('foo')}']);
      });

      test('a second prepare on the same rule drops the first sources', () {
        final ArbUnusedRule rule = ArbUnusedRule();
        final LintEngine engine = LintEngine(<LintRule>[rule]);
        expect(engine.run(files('l.foo')), isEmpty);
        expect(engine.run(files('l.bar')), hasLength(1));
        expect(engine.run(files('l.foo')), isEmpty);
      });
    });
  });
}
