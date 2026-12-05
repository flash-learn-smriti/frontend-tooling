import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path =
      'packages/a/lib/src/presentation/cubits/a_cubit/cubit.dart';
  List<int> run(String body) => violationLines(
    EmitAfterAwaitRule(),
    'class ACubit extends Cubit<int> {\n'
    '  ACubit() : super(0);\n'
    '  Future<void> load() async {\n$body  }\n}\n',
    path: path,
  );

  test('flags an emit after an await with no isClosed check', () {
    expect(run('    emit(1);\n    await f();\n    emit(2);\n'), <int>[6]);
  });

  test('flags an emit whose argument awaits', () {
    expect(run('    emit(await f());\n'), <int>[4]);
  });

  test('passes an emit guarded by isClosed after the await', () {
    expect(
      run('    await f();\n    if (isClosed) { return; }\n    emit(2);\n'),
      isEmpty,
    );
  });

  test('flags an emit in a synchronous closure after the await', () {
    expect(
      run(
        '    final R r = await f();\n    r.match((L l) => emit(1), (V v) {});\n',
      ),
      <int>[5],
    );
  });

  test('flags an emit inside await for', () {
    expect(
      run('    await for (final int x in s) {\n      emit(x);\n    }\n'),
      <int>[5],
    );
  });

  test('checks extensions on a bloc and ignores other classes', () {
    expect(
      violationLines(
        EmitAfterAwaitRule(),
        'extension _H on ABloc {\n'
        '  Future<void> _onX(E e, Emitter<S> emit) async {\n'
        '    await f();\n    emit(S());\n  }\n}\n'
        'class Other {\n'
        '  Future<void> x() async {\n    await f();\n    emit(1);\n  }\n}\n',
        path: path,
      ),
      <int>[4],
    );
  });
}
