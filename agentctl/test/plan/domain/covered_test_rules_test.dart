import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kChain = 'docs/specs/topic/chains/01-first';
const String _kStepB = '$_kChain/01-02-b.md';
const String _kMirror = 'packages/demo/test/demo_test.dart';

String _tests(String file) => '\n  - file: $file\n    cases: ["covers it"]';

List<String> _unlisted(List<String> issues) => <String>[
  for (final String i in issues)
    if (i.contains(_kMirror) && i.contains('01-02')) i,
];

void main() {
  late Fixture f;

  setUp(() async {
    f = (await Fixture.create())
      ..write(
        '$_kChain/01-01-a.md',
        stepFile2(fields: <String, String>{'tests': _tests(_kMirror)}),
      );
  });
  tearDown(() => f.dispose());

  test('reports a step that changes lib an earlier step test covers without '
      'listing the test mirror (C2)', () {
    f.write(
      _kStepB,
      stepFile2(
        id: '01-02',
        fields: <String, String>{'files': '[packages/demo/lib/demo.dart]'},
      ),
    );
    final List<String> hits = _unlisted(planIssuesOf(f));
    expect(hits, hasLength(1));
    expect(hits.single, contains(_kStepB));
    expect(hits.single, contains('packages/demo/lib/demo.dart'));
  });

  test('accepts a step that lists the test mirror in its own tests (C2)', () {
    f.write(
      _kStepB,
      stepFile2(
        id: '01-02',
        fields: <String, String>{'tests': _tests(_kMirror)},
      ),
    );
    expect(_unlisted(planIssuesOf(f)), isEmpty);
  });

  test('accepts a step that lists a boundary test of the package instead', () {
    f.write(
      _kStepB,
      stepFile2(
        id: '01-02',
        fields: <String, String>{
          'files': '[packages/demo/lib/demo.dart]',
          'tests': _tests('packages/demo/test/boundary/demo_flow_test.dart'),
        },
      ),
    );
    expect(_unlisted(planIssuesOf(f)), isEmpty);
  });

  test('accepts a step whose lib no earlier step test mirrors (C2)', () {
    f.write(
      _kStepB,
      stepFile2(
        id: '01-02',
        fields: <String, String>{'files': '[packages/demo/lib/other.dart]'},
      ),
    );
    expect(_unlisted(planIssuesOf(f)), isEmpty);
  });

  test('does not report the step that itself introduces the test mirror '
      '(C2)', () {
    expect(<String>[
      for (final String i in planIssuesOf(f))
        if (i.contains(_kMirror) && i.contains('01-01-a.md')) i,
    ], isEmpty);
  });

  test('does not report a step whose only earlier mirror is a later step '
      '(C2)', () {
    f
      ..write(
        '$_kChain/01-01-a.md',
        stepFile2(
          fields: <String, String>{'files': '[packages/demo/lib/demo.dart]'},
        ),
      )
      ..write(
        _kStepB,
        stepFile2(
          id: '01-02',
          fields: <String, String>{'tests': _tests(_kMirror)},
        ),
      );
    expect(_unlisted(planIssuesOf(f)), isEmpty);
  });

  test(
    'reports the exact message for a lib file an earlier test covers (C2)',
    () {
      f.write(
        _kStepB,
        stepFile2(
          id: '01-02',
          fields: <String, String>{'files': '[packages/demo/lib/demo.dart]'},
        ),
      );
      expect(
        planIssuesOf(f),
        contains(
          'docs/specs/topic/chains/01-first/01-02-b.md: files: '
          'packages/demo/lib/demo.dart is covered by '
          'packages/demo/test/demo_test.dart from an earlier step; list '
          'packages/demo/test/demo_test.dart in tests:',
        ),
      );
    },
  );

  test('reports each uncovered lib file of a step, in the order listed (C2)', () {
    f
      ..write(
        '$_kChain/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'tests':
                '\n  - file: $_kMirror\n    cases: ["covers it"]'
                '\n  - file: packages/demo/test/extra_test.dart\n'
                '    cases: ["covers it"]',
          },
        ),
      )
      ..write(
        _kStepB,
        stepFile2(
          id: '01-02',
          fields: <String, String>{
            'files':
                '[packages/demo/lib/demo.dart, packages/demo/lib/extra.dart]',
          },
        ),
      );
    expect(
      <String>[
        for (final String i in planIssuesOf(f))
          if (i.startsWith('$_kStepB: files:')) i,
      ],
      <String>[
        '$_kStepB: files: packages/demo/lib/demo.dart is covered by $_kMirror from an earlier step; list $_kMirror in tests:',
        '$_kStepB: files: packages/demo/lib/extra.dart is covered by packages/demo/test/extra_test.dart from an earlier step; list packages/demo/test/extra_test.dart in tests:',
      ],
    );
  });

  test('does not report a step that is already done (C2)', () {
    f.write(
      _kStepB,
      stepFile2(
        id: '01-02',
        fields: <String, String>{'files': '[packages/demo/lib/demo.dart]'},
      ),
    );
    expect(_unlisted(planIssuesOf(f, done: <String>{'01-02'})), isEmpty);
  });

  test('does not report a human step (C2)', () {
    f.write(
      _kStepB,
      stepFile2(
        id: '01-02',
        fields: <String, String>{
          'files': '[packages/demo/lib/demo.dart]',
          'runner': 'human',
        },
      ),
    );
    expect(_unlisted(planIssuesOf(f)), isEmpty);
  });

  test('does not report a lib file that has no mirror test path (C2)', () {
    f.write(
      _kStepB,
      stepFile2(
        id: '01-02',
        fields: <String, String>{'files': '[packages/demo/lib/demo.txt]'},
      ),
    );
    expect(_unlisted(planIssuesOf(f)), isEmpty);
  });
}
