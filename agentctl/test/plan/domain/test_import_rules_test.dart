import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kChain = 'docs/specs/topic/chains/01-first';
const String _kStepA = '$_kChain/01-01-a.md';
const String _kStepB = '$_kChain/01-02-b.md';
const String _kTest = 'packages/demo/test/palette_test.dart';
const String _kMissing = 'packages/demo/lib/palette_body.dart';

String _tests(String file) => '\n  - file: $file\n    cases: ["covers it"]';

String _import(String target) =>
    "import 'package:demo/$target';\n\nvoid main() {}\n";

List<String> _unreachable(Fixture f) => <String>[
  for (final String i in planIssuesOf(f))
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
}
