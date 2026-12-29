import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String kPubspecPath = 'packages/foo/pubspec.yaml';
const String kCaretId = 'smriti/caret-constraint';

List<LintViolation> _run(String source, {String path = kPubspecPath}) =>
    LintEngine(<LintRule>[const CaretConstraintRule()])
        .run(<String, String>{path: source});

List<int> _lines(String source, {String path = kPubspecPath}) => <int>[
  for (final LintViolation v in _run(source, path: path)) v.line,
];

String _deps(String entry, {String section = 'dependencies'}) =>
    'name: foo\n$section:\n  $entry\n';

void main() {
  group('CaretConstraintRule identity', () {
    test('has the rule id', () {
      expect(const CaretConstraintRule().id, kCaretId);
    });

    test('points at the versioning guide', () {
      expect(
        const CaretConstraintRule().guide,
        'docs/guides/code_style.md#Versioning',
      );
    });

    test('covers its id and message phrase', () {
      expect(const CaretConstraintRule().covers, <String>[
        kCaretId,
        'caret constraint',
      ]);
    });

    test('appears in the default lint rules', () {
      expect(defaultLintRules().map((LintRule r) => r.id), contains(kCaretId));
    });
  });

  group('CaretConstraintRule flags', () {
    test('a bare version under dependencies', () {
      expect(_lines(_deps('intl: 0.20.2')), <int>[3]);
    });

    test('a range string under dependencies', () {
      expect(_lines(_deps("intl: '>=0.20.0 <0.21.0'")), <int>[3]);
    });

    test('any under dependencies', () {
      expect(_lines(_deps('intl: any')), <int>[3]);
    });

    test('a quoted bare version under dependencies', () {
      expect(_lines(_deps("intl: '0.20.2'")), <int>[3]);
    });

    test('a bare version under dev_dependencies', () {
      expect(_lines(_deps('test: 1.25.0', section: 'dev_dependencies')), <int>[
        3,
      ]);
    });

    test('each offending entry on its own key line', () {
      expect(
        _lines('name: foo\ndependencies:\n  a: 1.0.0\n  b: ^1.0.0\n  c: any\n'),
        <int>[3, 5],
      );
    });

    test('the message names the dependency and its constraint', () {
      expect(
        _run(_deps('intl: 0.20.2')).single.message,
        '`intl: 0.20.2` needs a caret constraint (`^x.y.z`)',
      );
    });

    test('an app pubspec', () {
      expect(
        _lines(_deps('intl: 0.20.2'), path: 'apps/smriti/pubspec.yaml'),
        <int>[3],
      );
    });

    test('a tool pubspec', () {
      expect(
        _lines(_deps('intl: 0.20.2'), path: 'tool/ws_runner/pubspec.yaml'),
        <int>[3],
      );
    });

    test('a blank line inside the section does not end it', () {
      expect(
        _lines('name: foo\ndependencies:\n  a: 1.0.0\n\n  b: 1.0.0\n'),
        <int>[3, 5],
      );
    });

    test('a comment line inside the section does not end it', () {
      expect(
        _lines('name: foo\ndependencies:\n  a: 1.0.0\n# note\n  b: 1.0.0\n'),
        <int>[3, 5],
      );
    });

    test('violations across sections come back in line order', () {
      expect(
        _lines(
          'name: foo\ndev_dependencies:\n  test: 1.25.0\n'
          'dependencies:\n  intl: 0.20.2\n',
        ),
        <int>[3, 5],
      );
    });
  });

  group('CaretConstraintRule section headers', () {
    test('a section header with a trailing comment is scanned', () {
      expect(
        _lines('name: foo\ndependencies:  # note\n  intl: 0.20.2\n'),
        <int>[3],
      );
    });

    test('a CRLF pubspec is scanned', () {
      expect(_lines('name: foo\r\ndependencies:\r\n  intl: 0.20.2\r\n'), <int>[
        3,
      ]);
    });

    test('a blank CRLF line inside the section does not end it', () {
      expect(
        _lines(
          'name: foo\r\ndependencies:\r\n  a: 1.0.0\r\n\r\n'
          '  b: 1.0.0\r\n',
        ),
        <int>[3, 5],
      );
    });

    test('a commented-out header is not a section', () {
      expect(_run('name: foo\n# dependencies:\n  intl: 0.20.2\n'), isEmpty);
    });
  });

  group('CaretConstraintRule does not flag', () {
    test('a caret constraint', () {
      expect(_run(_deps('intl: ^0.20.2')), isEmpty);
    });

    test('a quoted caret constraint', () {
      expect(_run(_deps("intl: '^0.20.2'")), isEmpty);
    });

    test('a workspace package with a null value', () {
      expect(_run(_deps('core:')), isEmpty);
    });

    test('an sdk dependency', () {
      expect(_run(_deps('flutter:\n    sdk: flutter')), isEmpty);
    });

    test('a path dependency', () {
      expect(_run(_deps('foo:\n    path: ../foo')), isEmpty);
    });

    test('a git dependency', () {
      expect(
        _run(_deps('foo:\n    git:\n      url: https://example.com/foo.git')),
        isEmpty,
      );
    });

    test('a hosted dependency map', () {
      expect(
        _run(
          _deps('foo:\n    hosted: https://example.com\n    version: 1.0.0'),
        ),
        isEmpty,
      );
    });

    test('a bare version under dependency_overrides', () {
      expect(
        _run(_deps('intl: 0.20.2', section: 'dependency_overrides')),
        isEmpty,
      );
    });

    test('the root pubspec.yaml', () {
      expect(_run(_deps('intl: 0.20.2'), path: 'pubspec.yaml'), isEmpty);
    });

    test('a pubspec without dependency sections', () {
      expect(_run('name: foo\nversion: 1.0.0\n'), isEmpty);
    });

    test('a list value', () {
      expect(_run(_deps('intl:\n    - a')), isEmpty);
    });

    test('an empty dependencies section', () {
      expect(_run('name: foo\ndependencies:\n'), isEmpty);
    });

    test('a dependencies value that is not a map', () {
      expect(_run('name: foo\ndependencies: intl\n'), isEmpty);
    });

    test('a pubspec that does not parse as yaml', () {
      expect(_run('name: foo\ndependencies:\n  intl: [0.20.2\n'), isEmpty);
    });

    test('a yaml document that is not a map', () {
      expect(_run('- intl\n- 0.20.2\n'), isEmpty);
    });

    test('a file whose name only ends in pubspec.yaml', () {
      expect(
        _run(_deps('intl: 0.20.2'), path: 'packages/foo/mypubspec.yaml'),
        isEmpty,
      );
    });
  });

  group('CaretConstraintRule suppression', () {
    test('a yaml lint-allow comment above the key silences it', () {
      expect(
        _run(
          'name: foo\ndependencies:\n'
          '  # lint-allow: smriti/caret-constraint — pinned upstream\n'
          '  intl: 0.20.2\n',
        ),
        isEmpty,
      );
    });

    test('a lint-allow for another rule does not silence it', () {
      expect(
        _lines(
          'name: foo\ndependencies:\n'
          '  # lint-allow: smriti/comments — reason\n'
          '  intl: 0.20.2\n',
        ),
        <int>[4],
      );
    });

    test('a lint-allow comment silences only the key directly below it', () {
      expect(
        _lines(
          'name: foo\ndependencies:\n'
          '  # lint-allow: smriti/caret-constraint — pinned upstream\n'
          '  a: 1.0.0\n'
          '  b: 1.0.0\n',
        ),
        <int>[5],
      );
    });
  });
}
