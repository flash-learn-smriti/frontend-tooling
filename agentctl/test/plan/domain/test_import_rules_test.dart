import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kChain = 'docs/specs/topic/chains/01-first';
const String _kStepA = '$_kChain/01-01-a.md';
const String _kStepB = '$_kChain/01-02-b.md';
const String _kTest = 'packages/demo/test/palette_test.dart';
const String _kMissing = 'packages/demo/lib/palette_body.dart';
const String _kOtherTest = 'packages/demo/test/palette_other_test.dart';

String _tests(String file) => '\n  - file: $file\n    cases: ["covers it"]';

String _import(String target) =>
    "import 'package:demo/$target';\n\nvoid main() {}\n";

List<String> _unreachable(Fixture f, {Set<String> done = const <String>{}}) =>
    <String>[
      for (final String i in planIssuesOf(f, done: done))
        if (i.contains(_kMissing)) i,
    ];

void main() {
  late Fixture f;

  setUp(() async {
    f = await Fixture.create();
  });
  tearDown(() => f.dispose());

  test('reports a listed test importing a lib file that does not exist and '
      'is in no files: (E1)', () {
    f
      ..write(_kTest, _import('palette_body.dart'))
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'tests': _tests(_kTest)}),
      );
    final List<String> hits = _unreachable(f);
    expect(hits, hasLength(1));
    expect(hits.single, contains(_kStepA));
    expect(hits.single, contains(_kTest));
    expect(hits.single, contains('files:'));
  });

  test('accepts the import when the same step lists the lib file in '
      'files: (E1)', () {
    f
      ..write(_kTest, _import('palette_body.dart'))
      ..write(
        _kStepA,
        stepFile2(
          fields: <String, String>{
            'tests': _tests(_kTest),
            'files': '[packages/demo/lib/demo.dart, $_kMissing]',
          },
        ),
      );
    expect(_unreachable(f), isEmpty);
  });

  test('accepts the import when an earlier step lists the lib file in '
      'files: (E1)', () {
    f
      ..write(_kTest, _import('palette_body.dart'))
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'files': '[$_kMissing]'}),
      )
      ..write(
        _kStepB,
        stepFile2(
          id: '01-02',
          fields: <String, String>{'tests': _tests(_kTest)},
        ),
      );
    expect(_unreachable(f), isEmpty);
  });

  test('reports when only a later step lists the lib file (E1)', () {
    f
      ..write(_kTest, _import('palette_body.dart'))
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'tests': _tests(_kTest)}),
      )
      ..write(
        _kStepB,
        stepFile2(
          id: '01-02',
          fields: <String, String>{'files': '[$_kMissing]'},
        ),
      );
    expect(_unreachable(f), hasLength(1));
  });

  test('accepts an import of a lib file that already exists (E1)', () {
    f
      ..write(_kTest, _import('demo.dart'))
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'tests': _tests(_kTest)}),
      );
    expect(<String>[
      for (final String i in planIssuesOf(f))
        if (i.contains('packages/demo/lib/demo.dart') && i.contains(_kTest)) i,
    ], isEmpty);
  });

  test('ignores imports of other packages and a test file not on disk '
      '(E1)', () {
    f
      ..write(
        'packages/demo/test/other_test.dart',
        "import 'package:test/test.dart';\n"
            "import 'package:other/palette_body.dart';\n\nvoid main() {}\n",
      )
      ..write(
        _kStepA,
        stepFile2(
          fields: <String, String>{
            'tests':
                '${_tests('packages/demo/test/other_test.dart')}'
                '${_tests('packages/demo/test/not_written_yet_test.dart')}',
          },
        ),
      );
    expect(_unreachable(f), isEmpty);
    expect(
      planIssuesOf(f).where((String i) => i.contains('palette_body')),
      isEmpty,
    );
  });

  test('skips a step listed in done (E1)', () {
    f
      ..write(_kTest, _import('palette_body.dart'))
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'tests': _tests(_kTest)}),
      );
    expect(_unreachable(f, done: <String>{'01-01'}), isEmpty);
  });

  test('skips a human step (E1)', () {
    f
      ..write(_kTest, _import('palette_body.dart'))
      ..write(
        _kStepA,
        stepFile2(
          fields: <String, String>{'tests': _tests(_kTest), 'runner': 'human'},
        ),
      );
    expect(_unreachable(f), isEmpty);
  });

  test('reports a missing lib file once per step however many tests import '
      'it (E1)', () {
    f
      ..write(_kTest, _import('palette_body.dart'))
      ..write(_kOtherTest, _import('palette_body.dart'))
      ..write(
        _kStepA,
        stepFile2(
          fields: <String, String>{
            'tests': '${_tests(_kTest)}${_tests(_kOtherTest)}',
          },
        ),
      );
    final List<String> hits = _unreachable(f);
    expect(hits, hasLength(1));
    expect(hits.single, contains(_kTest));
    expect(hits.single, isNot(contains(_kOtherTest)));
  });

  test('reports each missing lib file in import order with the exact message '
      '(E1)', () {
    f
      ..write(
        _kTest,
        "import 'package:demo/palette_body.dart';\n"
        "import 'package:demo/zeta_body.dart';\n\nvoid main() {}\n",
      )
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'tests': _tests(_kTest)}),
      );
    const String palette =
        '$_kStepA: tests: $_kTest imports $_kMissing, which does not exist and '
        'is in no files: of this or an earlier step; add $_kMissing to '
        'files: of this or an earlier step';
    const String zeta =
        '$_kStepA: tests: $_kTest imports packages/demo/lib/zeta_body.dart, '
        'which does not exist and is in no files: of this or an earlier '
        'step; add packages/demo/lib/zeta_body.dart to files: of this or an '
        'earlier step';
    expect(
      <String>[
        for (final String i in planIssuesOf(f))
          if (i.contains(_kTest) && i.contains('does not exist')) i,
      ],
      <String>[palette, zeta],
    );
  });

  test('checks export directives as well as imports (E1)', () {
    f
      ..write(_kTest, "export 'package:demo/palette_body.dart';\n")
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'tests': _tests(_kTest)}),
      );
    expect(_unreachable(f), hasLength(1));
  });

  test('resolves a nested package path under lib/ (E1)', () {
    f
      ..write(_kTest, _import('palette/body.dart'))
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'tests': _tests(_kTest)}),
      );
    expect(<String>[
      for (final String i in planIssuesOf(f))
        if (i.contains('imports packages/demo/lib/palette/body.dart,')) i,
    ], hasLength(1));
  });

  test('ignores a relative import, which names no package (E1)', () {
    f
      ..write(_kTest, "import 'palette_body.dart';\n\nvoid main() {}\n")
      ..write(
        _kStepA,
        stepFile2(fields: <String, String>{'tests': _tests(_kTest)}),
      );
    expect(_unreachable(f), isEmpty);
  });
}
