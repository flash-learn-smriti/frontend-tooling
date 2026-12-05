import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:test/test.dart';
import 'package:ws_runner/src/lint/source_comments.dart';

void main() {
  List<SourceComment> parse(String source) => sourceComments(
    parseString(content: source, throwIfDiagnostics: false).unit,
    source,
  );

  test('body strips every leading slash and at most one space', () {
    expect(
      parse('//a\n// b\n///  c  \n//// d\n/// e\n')
          .map((SourceComment c) => c.body),
      <String>['a', 'b', ' c', 'd', 'e'],
    );
  });

  test('ignoredNames splits on commas and whitespace', () {
    final List<SourceComment> c = parse(
      '// ignore: a_b, c_d\n'
      '// ignore_for_file: x\ty , z  w\n'
      '// ignore:\n'
      '// ignore: ,\n'
      '// not ignore: a\n'
      '/// ignore: a\n'
      '/* ignore: a */\n',
    );
    expect(c.map(ignoredNames), <List<String>?>[
      <String>['a_b', 'c_d'],
      <String>['x', 'z'],
      <String>[],
      <String>[],
      null,
      null,
      null,
    ]);
  });

  test('line numbers and offsets point at each comment', () {
    final List<SourceComment> c = parse('int a = 1;\n\n// x\n  // y\n');
    expect(c.map((SourceComment e) => e.line), <int>[3, 4]);
    expect(c.map((SourceComment e) => e.offset), <int>[12, 19]);
  });

  test('trailing is true only when code precedes the comment on its line', () {
    final List<SourceComment> c = parse(
      'int a = 1; // t\n'
      '\t// tab\n'
      '  // unicode space\n'
      '  /* b */ int b = 2;\n'
      'int c = /* m */ 3;\n',
    );
    expect(c.map((SourceComment e) => e.trailing), <bool>[
      true,
      false,
      false,
      false,
      true,
    ]);
  });

  test('block and doc classification', () {
    final List<SourceComment> c = parse('/* a */\n/// b\n//// c\n// d\n');
    expect(c.map((SourceComment e) => e.isBlock), <bool>[
      true,
      false,
      false,
      false,
    ]);
    expect(c.map((SourceComment e) => e.isDoc), <bool>[
      false,
      true,
      false,
      false,
    ]);
  });
}
