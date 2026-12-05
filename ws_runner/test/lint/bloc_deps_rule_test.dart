import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path =
      'packages/a/lib/src/presentation/cubits/a_cubit/cubit.dart';

  test('flags repository parameters, typed or through a field', () {
    expect(
      violationLines(
        BlocDepsRule(),
        'class ACubit extends Cubit<int> {\n'
        '  ACubit(this._repo, {required BRepositoryInterface b}) : super(0);\n'
        '  final ARepository _repo;\n'
        '}\n',
        path: path,
      ),
      <int>[2, 2],
    );
  });

  test('passes use cases and non-bloc classes', () {
    expect(
      violationLines(
        BlocDepsRule(),
        'class ABloc extends Bloc<E, S> {\n'
        '  ABloc({required FetchA fetch}) : super(S());\n'
        '}\n'
        'class Service {\n'
        '  Service(ARepository r);\n'
        '}\n',
        path: path,
      ),
      isEmpty,
    );
  });
}
