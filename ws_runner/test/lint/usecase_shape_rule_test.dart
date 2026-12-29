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

  test('reports the exact public method message', () {
    expect(
      run(
        'class A {\n'
        '  Future<Either<Failure, int>> execute() => throw 0;\n'
        '  void call() {}\n'
        '}\n',
      ),
      <String>[
        '3 A.call is public; a use case has one public method, `execute` — make it private or a use case of its own',
      ],
    );
  });

  test('reports each invalid execute return type with its exact message', () {
    expect(
      run(
        'class A {\n'
        '  Either<Failure> execute() => throw 0;\n'
        '}\n'
        'class B {\n'
        '  Future<int> execute() => throw 0;\n'
        '}\n'
        'class C {\n'
        '  execute() => throw 0;\n'
        '}\n'
        'class D {\n'
        '  Either<int, Failure> execute() => throw 0;\n'
        '}\n',
      ),
      <String>[
        '2 A.execute returns `Either<Failure>`; return `Either<Failure, T>`, a Future/Stream of it, or `void`/`Future<void>`',
        '5 B.execute returns `Future<int>`; return `Either<Failure, T>`, a Future/Stream of it, or `void`/`Future<void>`',
        '8 C.execute returns `dynamic`; return `Either<Failure, T>`, a Future/Stream of it, or `void`/`Future<void>`',
        '11 D.execute returns `Either<int, Failure>`; return `Either<Failure, T>`, a Future/Stream of it, or `void`/`Future<void>`',
      ],
    );
  });

  test('passes Future<void> and FutureOr of an Either', () {
    for (final String type in <String>[
      'Future<void>',
      'FutureOr<Either<Failure, int>>',
    ]) {
      expect(
        run('class A {\n  $type execute() => throw 0;\n}\n'),
        isEmpty,
        reason: type,
      );
    }
  });

  test('ignores getters, setters, operators, statics and private classes', () {
    expect(
      run(
        'class A {\n'
        '  Future<Either<Failure, int>> execute() => throw 0;\n'
        '  int get value => 1;\n'
        '  set value(int v) {}\n'
        '  static int make() => 1;\n'
        '  bool operator ==(Object o) => true;\n'
        '  void _helper() {}\n'
        '}\n'
        'class _Hidden {\n'
        '  void run() {}\n'
        '}\n',
      ),
      isEmpty,
    );
  });
}
