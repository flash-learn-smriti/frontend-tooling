import 'package:agentctl/src/gates/domain/double_swap_check.dart';
import 'package:test/test.dart';

const String kPath = 'packages/foo/test/a_test.dart';

const String kBefore = '''
import 'package:bloc_test/bloc_test.dart';

class MockFooBloc extends MockBloc<FooEvent, FooState>
    implements FooBloc {}

void main() {
  test('x', () => expect(1, 1));
}
''';

String _diff(List<String> hunks) => <String>[
  'diff --git a/$kPath b/$kPath',
  'index 1111111..2222222 100644',
  '--- a/$kPath',
  '+++ b/$kPath',
  ...hunks,
  '',
].join('\n');

final String kSwap = _diff(<String>[
  '@@ -1 +1 @@',
  "-import 'package:bloc_test/bloc_test.dart';",
  "+import '../support/mock_foo_bloc.dart';",
  '@@ -3,3 +2,0 @@',
  '-class MockFooBloc extends MockBloc<FooEvent, FooState>',
  '-    implements FooBloc {}',
  '-',
]);

void main() {
  group('onlySwapsDoubles', () {
    test('is true for a double swapped for an import of the shared one', () {
      expect(onlySwapsDoubles(kSwap, kBefore), isTrue);
    });

    test('is false when a test body changes too', () {
      final String diff = _diff(<String>[
        '@@ -3,3 +2,0 @@',
        '-class MockFooBloc extends MockBloc<FooEvent, FooState>',
        '-    implements FooBloc {}',
        '-',
        '@@ -7 +4 @@',
        "-  test('x', () => expect(1, 1));",
        "+  test('x', () => expect(1, 2));",
      ]);
      expect(onlySwapsDoubles(diff, kBefore), isFalse);
    });

    test('is false for a created file, which has no base', () {
      expect(onlySwapsDoubles(kSwap, null), isFalse);
    });

    test('is false for an empty diff', () {
      expect(onlySwapsDoubles('', kBefore), isFalse);
    });
  });
}
