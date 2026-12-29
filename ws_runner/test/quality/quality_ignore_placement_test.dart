import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:test/test.dart';
import 'package:ws_runner/src/quality/quality_ignore.dart';

QualityIgnores _parse(String source) => parseQualityIgnores(
  parseString(content: source, throwIfDiagnostics: false).unit,
  source,
);

List<String> _issues(String source) => <String>[
  for (final QualityIgnoreIssue issue in _parse(source).issues)
    '${issue.line} ${issue.message}',
];

void main() {
  const String reason = 'the callers pass each argument separately';
  const String directive = '// quality-ignore: parameter-count — $reason';
  const String misplaced =
      'must stand before the first declaration: it covers the whole file';

  test('a word that only starts with quality-ignore is not a directive', () {
    final QualityIgnores parsed = _parse(
      '// quality-ignored by someone for a long while\n'
      '// quality-ignores things in a way nobody asked\n'
      'void f() {}\n',
    );

    expect(parsed.valid, isEmpty);
    expect(parsed.issues, isEmpty);
  });

  test('a bare directive word is still malformed', () {
    expect(
      _issues('// quality-ignore\nvoid f() {}\n').single,
      startsWith('1 malformed: write'),
    );
    expect(
      _issues('// quality-ignore:\nvoid f() {}\n').single,
      startsWith('1 malformed: write'),
    );
  });

  test('a directive after the first declaration is an issue', () {
    expect(
      _issues('void f() {}\n$directive\nvoid g() {}\n').single,
      '2 $misplaced',
    );
    expect(_parse('void f() {}\n$directive\n').valid, isEmpty);
  });

  test('a directive in a class body is an issue', () {
    expect(
      _issues('class A {\n  $directive\n  void f() {}\n}\n').single,
      '2 $misplaced',
    );
  });

  test('a directive between a doc comment and its declaration is an issue', () {
    expect(
      _issues('/// Docs.\n$directive\nclass A {}\n').single,
      '2 $misplaced',
    );
  });

  test(
    'a directive before the first declaration, doc and metadata included',
    () {
      expect(_parse('$directive\n/// Docs.\nclass A {}\n').valid, hasLength(1));
      expect(
        _parse("import 'dart:io';\n$directive\n@deprecated\nclass A {}\n")
            .valid,
        hasLength(1),
      );
    },
  );

  test('a file with only directives or no declarations is fine', () {
    expect(_parse("$directive\nimport 'dart:io';\n").valid, hasLength(1));
    expect(_parse('$directive\n').valid, hasLength(1));
  });
}
