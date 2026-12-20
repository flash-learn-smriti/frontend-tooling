import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

const String kRule = 'smriti/duplicate-test-double';
const String kShared = 'packages/foo/test/support/mocks.dart';
const String kLocal = 'packages/foo/test/a_test.dart';
const String kTestSupport = 'packages/test_support/lib/src/doubles.dart';
const String kMock =
    'class MockAppNotifier extends Mock implements AppNotifier {}';
const String kCopy =
    'class _MockAppNotifier extends Mock implements AppNotifier {}';

List<LintViolation> run(Map<String, String> files) => LintEngine(<LintRule>[
  DuplicateTestDoubleRule(testSupport: 'packages/test_support'),
]).run(files);

List<(String, int)> places(List<LintViolation> violations) => <(String, int)>[
  for (final LintViolation v in violations) (v.path, v.line),
];

void main() {
  setUpAll(kFixtureHost.applyLayout);
  test('covers only redeclaring a shared double', () {
    expect(
      DuplicateTestDoubleRule(testSupport: 'packages/test_support').covers,
      <String>[kRule, 'redeclare a shared double', 'mocks or factories'],
    );
  });

  test('flags a private copy of a shared double and names both', () {
    final List<LintViolation> found = run(<String, String>{
      kShared: kMock,
      kLocal: kCopy,
    });

    expect(places(found), <(String, int)>[(kLocal, 1)]);
    expect(
      found.single.message,
      allOf(
        contains('_MockAppNotifier'),
        contains('`MockAppNotifier`'),
        contains(kShared),
      ),
    );
  });

  test('flags a copy under integration_test', () {
    const String path = 'packages/foo/integration_test/b_test.dart';

    expect(
      places(run(<String, String>{kShared: kMock, path: kCopy})),
      <(String, int)>[(path, 1)],
    );
  });

  test('flags copies of Fake, MockBloc and MockCubit doubles', () {
    final List<LintViolation> found = run(<String, String>{
      kShared:
          'class FakeX extends Fake implements X {}\n'
          'class MockFooBloc extends MockBloc<E, S> implements FooBloc {}\n'
          'class MockFooCubit extends MockCubit<S> implements FooCubit {}\n',
      kLocal:
          'class _FakeX extends Fake implements X {}\n'
          'class _MockFooBloc extends MockBloc<E, S> implements FooBloc {}\n'
          'class _MockFooCubit extends MockCubit<S> implements FooCubit {}\n',
    });

    expect(places(found), <(String, int)>[
      (kLocal, 1),
      (kLocal, 2),
      (kLocal, 3),
    ]);
  });

  test('flags a copy of a test_support double and names its file', () {
    final List<LintViolation> found = run(<String, String>{
      kTestSupport: kMock,
      kLocal: kCopy,
    });

    expect(places(found), <(String, int)>[(kLocal, 1)]);
    expect(found.single.message, contains(kTestSupport));
  });

  test('ignores a shared double of another package', () {
    expect(
      run(<String, String>{
        'packages/bar/test/support/mocks.dart': kMock,
        kLocal: kCopy,
      }),
      isEmpty,
    );
  });

  test('ignores private copies that no shared file declares', () {
    expect(
      run(<String, String>{
        kLocal: kCopy,
        'packages/foo/test/b_test.dart': kCopy,
      }),
      isEmpty,
    );
  });

  test('ignores a double with members of its own', () {
    expect(
      run(<String, String>{
        kShared: kMock,
        kLocal:
            'class _ThrowingNotifier extends Fake implements AppNotifier {\n'
            '  @override\n'
            '  void dispose() {}\n'
            '}\n',
      }),
      isEmpty,
    );
  });

  test('ignores a double with different type arguments', () {
    expect(
      run(<String, String>{
        kShared: 'class MockFoo extends Mock implements Foo<int> {}',
        kLocal: 'class _MockFoo extends Mock implements Foo<String> {}',
      }),
      isEmpty,
    );
  });

  test('ignores a class that is not a mock or fake', () {
    expect(
      run(<String, String>{
        kShared: kMock,
        kLocal: 'class A implements AppNotifier {}',
      }),
      isEmpty,
    );
  });

  test('flags only the later of two shared declarations', () {
    const String later = 'packages/foo/test/support/z_mocks.dart';

    expect(
      places(run(<String, String>{later: kMock, kShared: kMock})),
      <(String, int)>[(later, 1)],
    );
  });

  test('finds the shared double in the workspace when checking one file', () {
    final List<LintViolation> found =
        LintEngine(<LintRule>[
          DuplicateTestDoubleRule(testSupport: 'packages/test_support'),
        ]).run(<String, String>{
          kLocal: kCopy,
        }, workspace: () => <String, String>{kShared: kMock});

    expect(places(found), <(String, int)>[(kLocal, 1)]);
  });

  test('is silenced by a lint-allow above the copy', () {
    expect(
      run(<String, String>{
        kShared: kMock,
        kLocal: '// lint-allow: $kRule — reason\n$kCopy\n',
      }),
      isEmpty,
    );
  });

  test('is one of the default rules', () {
    expect(defaultLintRules().map((LintRule r) => r.id), contains(kRule));
  });
}
