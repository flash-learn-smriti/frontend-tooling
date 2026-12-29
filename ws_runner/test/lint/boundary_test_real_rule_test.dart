import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

const String kBoundaryPath =
    'packages/feature_x/test/boundary/deck_flow_test.dart';
const String kPresentationPath =
    'packages/feature_x/test/presentation/pages/a_test.dart';
const String kMockBlocMessage =
    'MockDeckBloc mocks a bloc or cubit; a boundary test runs the real one';
const String kMockCubitMessage =
    'MockDeckCubit mocks a bloc or cubit; a boundary test runs the real one';
const String kMockRepositoryMessage =
    'MockDeckRepository mocks DeckRepositoryInterface; '
    'a boundary test fakes only what lies beyond the package';
const String kMockBlocTypeMessage =
    'MockDeckBloc mocks DeckBloc; '
    'a boundary test fakes only what lies beyond the package';
const String kWhenListenMessage =
    "whenListen stubs a bloc's states; a boundary test drives the real bloc";

void main() {
  test('flags a MockBloc double', () {
    expect(
      violationMessages(
        const BoundaryTestRealRule(),
        'void main() {}\n'
        '\n'
        'class MockDeckBloc extends MockBloc<DeckEvent, DeckState> {}\n',
        path: kBoundaryPath,
      ),
      <String>['3 $kMockBlocMessage'],
    );
  });

  test('flags a MockCubit double', () {
    expect(
      violationMessages(
        const BoundaryTestRealRule(),
        'void main() {}\n'
        '\n'
        'class MockDeckCubit extends MockCubit<DeckState> {}\n',
        path: kBoundaryPath,
      ),
      <String>['3 $kMockCubitMessage'],
    );
  });

  test('flags a mocktail mock of a repository interface', () {
    expect(
      violationMessages(
        const BoundaryTestRealRule(),
        'void main() {}\n'
        '\n'
        'class MockDeckRepository extends Mock implements '
        'DeckRepositoryInterface {}\n',
        path: kBoundaryPath,
      ),
      <String>['3 $kMockRepositoryMessage'],
    );
  });

  test('flags a mocktail mock of a bloc type', () {
    expect(
      violationMessages(
        const BoundaryTestRealRule(),
        'void main() {}\n'
        '\n'
        'class MockDeckBloc extends Mock implements DeckBloc {}\n',
        path: kBoundaryPath,
      ),
      <String>['3 $kMockBlocTypeMessage'],
    );
  });

  test('flags whenListen', () {
    expect(
      violationMessages(
        const BoundaryTestRealRule(),
        'void main() {\n'
        '  testWidgets("deck", (t) async {\n'
        '    whenListen(bloc, Stream.value(state));\n'
        '  });\n'
        '}\n',
        path: kBoundaryPath,
      ),
      <String>['3 $kWhenListenMessage'],
    );
  });

  test('passes fakes and mocks of collaborators beyond the package', () {
    expect(
      violationMessages(
        const BoundaryTestRealRule(),
        'class MockAnalytics extends Mock implements AnalyticsInterface {}\n'
        'class FakeClock extends Fake implements Clock {}\n'
        'class _FakeDestinations implements DeckDestinations {}\n',
        path: kBoundaryPath,
      ),
      isEmpty,
    );
  });

  test('ignores tests outside test/boundary', () {
    expect(
      violationMessages(
        const BoundaryTestRealRule(),
        'void main() {}\n'
        '\n'
        'class MockDeckBloc extends MockBloc<DeckEvent, DeckState> {}\n',
        path: kPresentationPath,
      ),
      isEmpty,
    );
  });
}
