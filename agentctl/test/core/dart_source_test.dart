import 'package:agentctl/src/core/dart_source.dart';
import 'package:test/test.dart';

const String _kMark =
    '/'
    '/ ignore: x';

const String _kSrc = r'''
void main() {
  group('SearchCards', () {
    // test('commented out', () {});
    test('returns titles', () {
      expect(1, 1);
      verify(() => repo.search()).called(1);
    });
    blocTest<SearchBloc, SearchState>(
      "emits loaded",
      build: build,
      expect: () => [loaded],
      verify: (_) {},
    );
    testWidgets('it\'s shown', (tester) async {
      await expectLater(find.text('x'), findsOneWidget);
    });
  });
}
''';

void main() {
  test('testDeclarations lists groups and tests, skipping comments', () {
    expect(testDeclarations(_kSrc), <String>[
      'group: SearchCards',
      'test: returns titles',
      'blocTest: emits loaded',
      "testWidgets: it's shown",
    ]);
  });

  test('testDeclarations joins a name split into adjacent literals', () {
    expect(
      testDeclarations(r"""
  test('falls back when device '
      "info throws (A3)", () {});
  group(r'raw \d ' 'costs \$5', () {});
"""),
      <String>[
        'test: falls back when device info throws (A3)',
        r'group: raw \d costs $5',
      ],
    );
  });

  test('testDeclarations finds fuzzProperty and property names', () {
    expect(
      testDeclarations('''
  fuzzProperty('round trips', integer(), (n) {
    expect(decode(encode(n)), n);
  });
  fuzzProperty(
    'never throws',
    fuzzText(),
    (s) => expect(() => parse(s), returnsNormally),
  );
  property('bounds hold', () {
    forAll(integer(), (n) => expect(clamp(n), lessThan(10)));
  });
  fuzzProperty<List<int>>('typed', fuzzList(), (xs) => expect(xs, xs));
'''),
      <String>[
        'fuzzProperty: round trips',
        'fuzzProperty: never throws',
        'property: bounds hold',
        'fuzzProperty: typed',
      ],
    );
  });

  test('assertionCount counts matcher calls and blocTest arguments', () {
    expect(assertionCount(_kSrc), 5);
  });

  test('stubCount finds the tdd-stub marker in either quote style', () {
    expect(
      stubCount('''
  int a() => throw UnimplementedError('tdd-stub');
  int b() => throw UnimplementedError("tdd-stub");
  int c() => throw UnimplementedError();
'''),
      2,
    );
  });

  test('stubCount skips the marker inside a string or comment', () {
    expect(
      stubCount(r"""
  const prompt = "throws `UnimplementedError('tdd-stub')` so it compiles";
  const raw = r'UnimplementedError("tdd-stub")';
  const escaped = 'it\'s UnimplementedError("tdd-stub")';
  const block = '''
UnimplementedError('tdd-stub')
''';
  // UnimplementedError('tdd-stub')
  /* a /* nested */ UnimplementedError('tdd-stub') */
  int a() => throw UnimplementedError('tdd-stub');
"""),
      1,
    );
  });

  test('withoutDirectives drops imports, exports with their show lines, and '
      'blank lines', () {
    const String src =
        "import 'a.dart';\n"
        "export 'b.dart'\n    show B,\n        C;\n\n"
        '// imports a\nvoid importAll() {\n  export(1);\n}\n';
    expect(
      withoutDirectives(src),
      '// imports a\nvoid importAll() {\n  export(1);\n}',
    );
  });

  test('isIgnoreComment spots ignore and ignore_for_file', () {
    expect(isIgnoreComment('  // ignore: avoid_print'), isTrue);
    expect(isIgnoreComment('// ignore_for_file: type=lint'), isTrue);
    expect(isIgnoreComment('// we ignore nothing here'), isFalse);
  });

  test('isIgnoreComment skips an ignore inside a single- or double-quoted '
      'string (A25)', () {
    expect(isIgnoreComment("final s = '$_kMark';"), isFalse);
    expect(isIgnoreComment('final s = "$_kMark";'), isFalse);
  });

  test('isIgnoreComment skips an ignore inside a raw string (A25)', () {
    expect(isIgnoreComment("final s = r'$_kMark';"), isFalse);
  });

  test('isIgnoreComment spots an ignore comment after a string on the same '
      'line (A25)', () {
    expect(isIgnoreComment("f('a'); $_kMark"), isTrue);
  });

  test('isIgnoreComment still spots a plain ignore comment and skips other '
      'comments (A25)', () {
    expect(isIgnoreComment(_kMark), isTrue);
    expect(isIgnoreComment('// we ignore nothing'), isFalse);
  });

  test('isGenerated covers codegen and l10n output', () {
    expect(isGenerated('packages/a/lib/x.freezed.dart'), isTrue);
    expect(isGenerated('packages/a/lib/x.pbenum.dart'), isTrue);
    expect(isGenerated('packages/a/lib/l10n/a_en.dart'), isTrue);
    expect(isGenerated('packages/a/lib/src/x.dart'), isFalse);
  });

  test('stripComments keeps URLs inside strings', () {
    expect(
      stripComments("var u = 'https://x.y'; // note"),
      contains('https://x.y'),
    );
    expect(
      stripComments("var u = 'https://x.y'; // note"),
      isNot(contains('note')),
    );
  });

  test('stripComments leaves the code before a line comment as it was', () {
    expect(stripComments('a; // note\nb;'), 'a; \nb;');
  });

  test('testDeclarations finds a test whose name follows a comment', () {
    const String src = """
test(
  // a long name follows
  "records 'x' as the owner (A9)",
  () {},
);
""";
    expect(testDeclarations(src), <String>[
      "test: records 'x' as the owner (A9)",
    ]);
  });

  test('maskedCode blanks comments and string literals, keeping offsets and '
      'newlines', () {
    expect(
      maskedCode("final a = 'x y'; // tail\n/* c */ int b = 1;"),
      'final a = ${' ' * 5}; ${' ' * 7}\n${' ' * 7} int b = 1;',
    );
  });

  test('maskedCode reads an escaped quote in a string, and a raw string has no '
      'escapes', () {
    expect(
      maskedCode(r"var s = 'it\'s'; var r = r'a\'; go();"),
      'var s = ${' ' * 7}; var r = r${' ' * 4}; go();',
    );
  });

  test('maskedCode ends an unterminated single-quoted string at its line', () {
    expect(maskedCode("f(r'a\\'b'); x;\ny;"), 'f(r${' ' * 4}b${' ' * 6}\ny;');
  });

  test('maskedCode keeps the newlines inside a triple-quoted string', () {
    expect(
      maskedCode("final s = '''a\nb''' ;"),
      'final s = ${' ' * 4}\n${' ' * 4} ;',
    );
  });

  test('maskedCode runs an unterminated block comment to the end', () {
    expect(maskedCode('a /* open\nb'), 'a ${' ' * 7}\n ');
  });

  test('maskedCode masks a line comment that has no newline after it', () {
    expect(maskedCode('x // end'), 'x ${' ' * 6}');
  });

  test('maskedCode masks a nested block comment as one comment', () {
    expect(maskedCode('/* a /* b */ c */ z'), '${' ' * 17} z');
  });

  test('maskedCode does not throw when the input ends with a backslash in a '
      'single-quoted string', () {
    expect(
      maskedCode(
        "x = 'a"
        r'\',
      ),
      'x = ${' ' * 3}',
    );
  });

  test('maskedCode does not throw when the input ends with a backslash in a '
      'double-quoted string', () {
    expect(
      maskedCode(
        'x = "a'
        r'\',
      ),
      'x = ${' ' * 3}',
    );
  });

  test('maskedCode does not throw when the input ends with a backslash in a '
      'triple-quoted string', () {
    expect(
      maskedCode(
        "x = '''a"
        r'\',
      ),
      'x = ${' ' * 5}',
    );
  });

  test(
    'stubCount still counts code before a string that ends in a backslash',
    () {
      expect(
        stubCount(
          "int a() => throw UnimplementedError('tdd-stub');\nx = 'a"
          r'\',
        ),
        1,
      );
    },
  );

  test('assertionCount counts every matcher and verify form', () {
    expect(
      assertionCount('''
  check(a);
  verifyNever(b);
  verifyInOrder([c]);
  verifyZeroInteractions(d);
  expectLater(e, f);
  errors: g;
  verify: h;
  expect: i;
  verify;
'''),
      8,
    );
  });

  test('testDeclarations skips a name that is not a literal or a longer '
      'identifier, and keeps an empty or backslash name as written', () {
    expect(
      testDeclarations(r"""
  test(name, () {});
  mytest('x', () {});
  test('', () {});
  test('a\nb', () {});
"""),
      <String>['test: ', r'test: a\nb'],
    );
  });

  test('stripComments keeps a // that follows a colon, as in a URL', () {
    expect(stripComments('uri = http://a.b; // c'), 'uri = http://a.b; ');
  });

  test('isGenerated covers mocks, gr and module codegen', () {
    expect(isGenerated('lib/src/a.mocks.dart'), isTrue);
    expect(isGenerated('lib/src/a.gr.dart'), isTrue);
    expect(isGenerated('lib/src/a.module.dart'), isTrue);
    expect(isGenerated('lib/src/a.dart.bak'), isFalse);
  });
}
