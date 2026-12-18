import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path =
      'packages/feature_a/lib/src/domain/repositories/a_repository_interface.dart';

  test('flags a public method returning no Either and no void', () {
    expect(
      violationLines(
        RepositoryEitherRule(),
        'abstract interface class ARepositoryInterface {\n'
        '  Future<Either<Failure, int>> a();\n'
        '  Stream<Either<Failure, int>> b();\n'
        '  void c();\n'
        '  Future<int> d();\n'
        '  Stream<Option<int>> e();\n'
        '}\n',
        path: path,
      ),
      <int>[5, 6],
    );
  });

  test('ignores other classes and non-domain files', () {
    final RepositoryEitherRule r = RepositoryEitherRule();
    expect(
      violationLines(
        r,
        'class ARepository {\n  int a() => 0;\n}\n',
        path: path,
      ),
      isEmpty,
    );
    expect(
      r.appliesTo('packages/storage/lib/src/a/a_repository_interface.dart'),
      isFalse,
    );
  });
}
