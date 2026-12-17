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
  // lint-allow: smriti/test-name — long
  "records 'x' as the owner (A9)",
  () {},
);
""";
    expect(testDeclarations(src), <String>[
      "test: records 'x' as the owner (A9)",
    ]);
  });
}
