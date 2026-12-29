import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _kReadme = 'packages/a/README.md';
const String _kSite = 'packages/a/lib/src/x.dart';

List<LintViolation> _violations(Map<String, String> sources) =>
    LintEngine(<LintRule>[PonytailKnownGapsRule()]).run(sources);

List<int> _lines(Map<String, String> sources) => <int>[
  for (final LintViolation v in _violations(sources)) v.line,
];

Map<String, String> _pkg(String readme, {String site = ''}) => <String, String>{
  _kReadme: readme,
  _kSite: site,
};

void main() {
  test('has the id, a guide path and is cross-file', () {
    final PonytailKnownGapsRule rule = PonytailKnownGapsRule();
    expect(rule.id, 'smriti/ponytail-known-gaps');
    expect(rule.guide, 'docs/guides/code_style.md#Comments');
    expect(rule.crossFile, isTrue);
  });

  group('listed sites', () {
    test('a site listed by a bullet naming its file is clean', () {
      expect(
        _violations(
          _pkg(
            '# A\n\n## Known gaps\n\n'
            '- Offset paging can shift a page (`lib/src/x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a /// doc comment site counts', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '- Offset paging can shift a page (`x.dart`).\n',
            site: 'class X {}\n/// ponytail: Offset paging can shift\nvoid f() {}\n',
          ),
        ),
        isEmpty,
      );
    });

    test('words wrapping onto the following comment lines are joined', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '- Offset paging can shift a page (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset\n// paging can shift\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a bullet continued on indented lines still names the file', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '- Offset paging can shift a page\n'
            '  (`lib/src/x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a bullet continued on unindented lines still names the file', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '- Offset paging can shift a page\n'
            '(`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        isEmpty,
      );
    });

    test('backticks, punctuation and extra spaces are ignored', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '- **Offset   paging, can shift** a page (`x.dart`).\n',
            site: 'class X {}\n// ponytail: `Offset` paging,  can shift\n',
          ),
        ),
        isEmpty,
      );
    });
  });

  group('violations', () {
    test('an unlisted site is reported on the heading with file and words', () {
      final List<LintViolation> v = _violations(
        _pkg(
          '# A\n\n## Known gaps\n\nNone.\n',
          site: 'class X {}\n// ponytail: Offset paging can shift\n',
        ),
      );
      expect(v, hasLength(1));
      expect(v.single.rule, 'smriti/ponytail-known-gaps');
      expect(v.single.path, _kReadme);
      expect(v.single.line, 3);
      expect(v.single.message, contains('x.dart'));
      expect(v.single.message, contains('Offset paging can'));
    });

    test('a bullet matching no site is reported on its own line', () {
      expect(
        _lines(
          _pkg(
            '## Known gaps\n\n'
            '- Offset paging can shift a page (`x.dart`).\n'
            '- Cache may go stale (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        <int>[4],
      );
    });

    test('a site under the right words but another file is reported twice', () {
      expect(
        _lines(
          _pkg(
            '## Known gaps\n\n'
            '- Offset paging can shift a page (`lib/src/y.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        <int>[1, 3],
      );
    });

    test('two sites in one file need a bullet for each phrase', () {
      const String site =
          'class X {}\n// ponytail: Offset paging can shift\n'
          '// ponytail: Cache may go stale\n';
      final List<LintViolation> v = _violations(
        _pkg(
          '## Known gaps\n\n'
          '- Offset paging can shift a page (`x.dart`).\n',
          site: site,
        ),
      );
      expect(v, hasLength(1));
      expect(v.single.line, 1);
      expect(v.single.message, contains('Cache may go'));
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '- Offset paging can shift a page (`x.dart`).\n'
            '- Cache may go stale (`x.dart`).\n',
            site: site,
          ),
        ),
        isEmpty,
      );
    });
  });

  group('sections', () {
    test('a README without a known gaps section is not checked', () {
      expect(
        _violations(
          _pkg(
            '# A\n\nSome prose.\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a known limits heading opens the section too', () {
      expect(
        _lines(
          _pkg(
            '## Known limits of the pager\n\nNone.\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        <int>[1],
      );
    });

    test('a level three known gaps heading opens the section too', () {
      expect(
        _lines(
          _pkg(
            '### Known gaps\n\nNone.\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        <int>[1],
      );
    });

    test('a sub-heading inside the section does not end it', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '### Deferred\n\n'
            '- Offset paging can shift a page (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        isEmpty,
      );
    });

    test('a heading of the same level ends the section', () {
      expect(
        _lines(
          _pkg(
            '## Known gaps\n\nNone.\n\n'
            '## Other\n\n'
            '- Offset paging can shift a page (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        <int>[1],
      );
    });

    test('a section with None. and no sites is clean', () {
      expect(_violations(_pkg('## Known gaps\n\nNone.\n')), isEmpty);
    });
  });

  group('ignored sites', () {
    test('ponytail under test/ or in another package is not a gap', () {
      expect(
        _violations(<String, String>{
          _kReadme: '## Known gaps\n\nNone.\n',
          'packages/a/test/a_test.dart': '// ponytail: Test only gap\n',
          'packages/b/lib/b.dart': '// ponytail: Other package gap\n',
        }),
        isEmpty,
      );
    });

    test('a paragraph after a blank line does not extend the bullet', () {
      expect(
        _lines(
          _pkg(
            '## Known gaps\n\n'
            '- Offset paging can shift a page\n\n'
            'See (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        <int>[1, 3],
      );
    });

    test('a bullet naming only a test site matches no site', () {
      expect(
        _lines(<String, String>{
          _kReadme: '## Known gaps\n\n- Test only gap (`a_test.dart`).\n',
          'packages/a/test/a_test.dart': '// ponytail: Test only gap\n',
        }),
        <int>[3],
      );
    });
  });

  group('parsing', () {
    test(
      'an unlisted site gets the exact message, phrase cut at four words',
      () {
        expect(
          _violations(
            _pkg(
              '# A\n\n## Known gaps\n\nNone.\n',
              site: 'class X {}\n// ponytail: Offset paging can shift a page\n',
            ),
          ).map((LintViolation v) => v.message),
          <String>[
            'ponytail: lib/src/x.dart "Offset paging can shift" is not listed under Known gaps',
          ],
        );
      },
    );

    test('an unmatched gap gets the exact message', () {
      final List<LintViolation> v = _violations(
        _pkg('## Known gaps\n\n- Cache may go stale (`x.dart`).\n'),
      );
      expect(v.single.line, 3);
      expect(
        v.single.message,
        "Known gaps entry matches no ponytail: in this package's lib/",
      );
    });

    test('a later known gaps section lists the site', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\nNone.\n\n## Other\n\n'
            '## Known gaps\n\n'
            '- Offset paging can shift a page (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        isEmpty,
      );
    });

    test('the heading of the first known gaps section is reported', () {
      expect(
        _lines(
          _pkg(
            '## Known gaps\n\nNone.\n\n## Known gaps\n\nNone.\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        <int>[1],
      );
    });

    test('a star bullet names its file like a dash bullet', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '* Offset paging can shift a page (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        isEmpty,
      );
    });

    test('the four phrase words must appear in order', () {
      expect(
        _lines(
          _pkg(
            '## Known gaps\n\n'
            '- paging offset can shift a page (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset paging can shift\n',
          ),
        ),
        <int>[1, 3],
      );
    });

    test('a /// line after a // site ends its phrase', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\n'
            '- paging can shift a page (`x.dart`).\n',
            site: 'class X {}\n// ponytail: Offset\n/// paging can shift\n',
          ),
        ).map((LintViolation v) => v.message),
        <String>[
          'ponytail: lib/src/x.dart "Offset" is not listed under Known gaps',
          "Known gaps entry matches no ponytail: in this package's lib/",
        ],
      );
    });

    test('a marker inside a string literal is not a site', () {
      expect(
        _violations(
          _pkg(
            '## Known gaps\n\nNone.\n',
            site: "final String s = 'ponytail: x';\n",
          ),
        ),
        isEmpty,
      );
    });

    test('a non-readme path is not checked', () {
      expect(
        PonytailKnownGapsRule().check(
          'packages/a/lib/x.dart',
          '## Known gaps\n',
        ),
        isEmpty,
      );
    });
  });
}
