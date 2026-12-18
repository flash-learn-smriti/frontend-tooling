import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  test('flags a concrete bloc or cubit built in a file with testWidgets', () {
    expect(
      violationLines(
        WidgetTestRealBlocRule(),
        'void main() {\n'
        '  testWidgets("a", (t) async {\n'
        '    final b = FooBloc(repo: r);\n'
        '    final c = new BarCubit();\n'
        '    final d = BazCubit.initial();\n'
        '  });\n'
        '}\n',
      ),
      <int>[3, 4, 5],
    );
  });

  test('allows mocks and files without testWidgets', () {
    expect(
      violationLines(
        WidgetTestRealBlocRule(),
        'void main() {\n'
        '  testWidgets("a", (t) async {\n'
        '    final b = MockFooBloc();\n'
        '    BlocProvider<FooBloc>.value(value: b);\n'
        '  });\n'
        '}\n',
      ),
      isEmpty,
    );
    expect(
      violationLines(
        WidgetTestRealBlocRule(),
        'void main() { test("a", () { FooBloc(); }); }\n',
      ),
      isEmpty,
    );
  });

  test(
    'allows real blocs in test and blocTest bodies of a widget-test file',
    () {
      expect(
        violationLines(
          WidgetTestRealBlocRule(),
          'void main() {\n'
          '  test("a", () { FooBloc(); });\n'
          '  blocTest<BarCubit, int>("b", build: () => BarCubit());\n'
          '  testWidgets("c", (t) async {\n'
          '    BazCubit();\n'
          '  });\n'
          '}\n',
        ),
        <int>[5],
      );
    },
  );
}
