import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/feature_a/lib/src/domain/usecases/a.dart';
  List<String> run(String src) =>
      violationMessages(UsecaseShapeRule(), src, path: path);

  test(
    'passes execute returning Either, a Future or Stream of it, or void',
    () {
      for (final String type in <String>[
        'Either<Failure, int>',
        'Future<Either<Failure, int>>',
        'Stream<Either<Failure, int>>',
        'void',
      ]) {
        expect(
          run('class A {\n  $type execute() => throw 0;\n  void _p() {}\n}\n'),
          isEmpty,
          reason: type,
        );
      }
    },
  );

  test('flags a missing execute and an extra public method', () {
    expect(run('class A {\n  void call() {}\n}\n'), <Object>[
      '1 A has no `execute` method',
      startsWith('2 A.call is public'),
    ]);
  });

  test('flags an execute that returns no Failure Either', () {
    expect(
      run(
        'class A {\n  Future<Either<Exception, int>> execute() => throw 0;\n}\n',
      ),
      <Matcher>[
        startsWith('2 A.execute returns `Future<Either<Exception, int>>`'),
      ],
    );
  });

  test('applies only under domain/usecases', () {
    final UsecaseShapeRule r = UsecaseShapeRule();
    expect(r.appliesTo(path), isTrue);
    expect(r.appliesTo('packages/a/lib/src/domain/entities/a.dart'), isFalse);
  });
}
