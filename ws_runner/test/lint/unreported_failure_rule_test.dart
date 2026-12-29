import 'package:test/test.dart';
import 'package:ws_runner/src/lint/unreported_failure_rule.dart';

import 'support/run_rule.dart';

const String kDataPath =
    'packages/search/lib/src/data/providers/a_provider.dart';
const String kDomainPath = 'packages/feature_a/lib/src/domain/a_usecase.dart';
const String kMessage =
    'this Left drops an unexpected exception without reporting it; pass it to '
    'captureStorageFailure or captureException first';

void main() {
  group('UnreportedFailureRule identity', () {
    test('has the rule id, guide and covers', () {
      const UnreportedFailureRule rule = UnreportedFailureRule();
      expect(rule.id, 'smriti/unreported-failure');
      expect(rule.guide, 'docs/guides/error_handling.md#Lint rules');
      expect(rule.covers, contains('drops the exception without reporting it'));
    });

    test('applies to data sources under an app or package lib', () {
      const UnreportedFailureRule rule = UnreportedFailureRule();
      expect(rule.appliesTo(kDataPath), isTrue);
      expect(rule.appliesTo('apps/smriti/lib/src/data/a_repo.dart'), isTrue);
    });

    test('does not apply outside data/, to tests or to non-lib code', () {
      const UnreportedFailureRule rule = UnreportedFailureRule();
      expect(rule.appliesTo(kDomainPath), isFalse);
      expect(
        rule.appliesTo('packages/feature_a/test/data/a_repo_test.dart'),
        isFalse,
      );
      expect(rule.appliesTo('packages/feature_a/data/a_repo.dart'), isFalse);
    });
  });

  group('UnreportedFailureRule flags a wildcard closure', () {
    test('an expression closure with (_) that builds a Left', () {
      expect(
        violationMessages(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (_) => const Left<Failure, int>(Failure.storage()),\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        <String>['4 $kMessage'],
      );
    });

    test('an expression closure with (__) that builds a Left', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (__) => const Left<Failure, int>(Failure.storage()),\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        <int>[4],
      );
    });

    test('an untyped Left(...) call in an expression closure', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (_) => Left(Failure.storage()),\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        <int>[4],
      );
    });

    test('a block closure with (_) that returns a Left', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (_) {\n'
          '      return const Left<Failure, int>(Failure.storage());\n'
          '    },\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        <int>[4],
      );
    });

    test('each unreported closure is reported on its own line', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (_) => const Left<Failure, int>(Failure.storage()),\n'
          '  ).then(\n'
          '    () => load(),\n'
          '    (_) => Left(Failure.storage()),\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        <int>[4, 7],
      );
    });
  });

  group('UnreportedFailureRule flags a catch that drops the exception', () {
    test('on X catch with no exception variable that returns a Left', () {
      expect(
        violationMessages(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() async {\n'
          '  try {\n'
          '    return right(await load());\n'
          '  } on StorageException {\n'
          '    return const Left<Failure, int>(Failure.storage());\n'
          '  }\n'
          '}\n',
          path: kDataPath,
        ),
        <String>['5 $kMessage'],
      );
    });

    test('a catch with an _ exception variable that returns a Left', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() async {\n'
          '  try {\n'
          '    return right(await load());\n'
          '  } on StorageException catch (_) {\n'
          '    return Left(Failure.storage());\n'
          '  }\n'
          '}\n',
          path: kDataPath,
        ),
        <int>[5],
      );
    });
  });

  group('UnreportedFailureRule allows', () {
    test('a Left of a feature failure enum, not a Failure', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() async {\n'
          '  try {\n'
          '    return right(await load());\n'
          '  } on Object {\n'
          '    return const Left<SyncFailureEnum, int>(SyncFailureEnum.unknown);\n'
          '  }\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('an expression closure with (e) and a captureException call', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (e) {\n'
          '      captureException(analytics, e);\n'
          '      return const Left<Failure, int>(Failure.storage());\n'
          '    },\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a (_) closure whose body calls captureStorageFailure', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (_) {\n'
          '      captureStorageFailure(analytics, cause);\n'
          '      return const Left<Failure, int>(Failure.storage());\n'
          '    },\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a (_) closure whose body calls captureException', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (_) {\n'
          '      captureException(analytics, cause);\n'
          '      return Left(Failure.storage());\n'
          '    },\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a (_) closure that builds no Left', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (_) => const Right<Failure, int>(0),\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a closure with two parameters, one of them a wildcard', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (a, _) => const Left<Failure, int>(Failure.storage()),\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a named-parameter closure that builds a Left without capture', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() {\n'
          '  return guard(\n'
          '    () => load(),\n'
          '    (e) => Left(e),\n'
          '  );\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('an empty catch with no exception variable', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'void f() {\n'
          '  try {\n'
          '    load();\n'
          '  } on StorageException {}\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('an on X catch (_) with an empty body', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'void f() {\n'
          '  try {\n'
          '    load();\n'
          '  } on StorageException catch (_) {}\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a catch that logs and returns no Left', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<int> f() async {\n'
          '  try {\n'
          '    return await load();\n'
          '  } on StorageException catch (_) {\n'
          '    log();\n'
          '    return 0;\n'
          '  }\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a catch with a named exception variable that returns a Left', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() async {\n'
          '  try {\n'
          '    return right(await load());\n'
          '  } on StorageException catch (e) {\n'
          '    return Left(Failure.storage());\n'
          '  }\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });

    test('a catch with _ that calls captureStorageFailure before a Left', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          'Future<Either<Failure, int>> f() async {\n'
          '  try {\n'
          '    return right(await load());\n'
          '  } on StorageException catch (_) {\n'
          '    captureStorageFailure(analytics, cause);\n'
          '    return Left(Failure.storage());\n'
          '  }\n'
          '}\n',
          path: kDataPath,
        ),
        isEmpty,
      );
    });
  });

  group('UnreportedFailureRule scope', () {
    const String source =
        'Future<Either<Failure, int>> f() {\n'
        '  return guard(\n'
        '    () => load(),\n'
        '    (_) => const Left<Failure, int>(Failure.storage()),\n'
        '  );\n'
        '}\n';

    test('the same code outside data/ is not flagged', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          source,
          path: kDomainPath,
        ),
        isEmpty,
      );
    });

    test('the same code in a test file is not flagged', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          source,
          path: 'packages/search/test/data/a_provider_test.dart',
        ),
        isEmpty,
      );
    });

    test('the same code under an app data/ is flagged', () {
      expect(
        violationLines(
          const UnreportedFailureRule(),
          source,
          path: 'apps/smriti/lib/src/data/a_provider.dart',
        ),
        <int>[4],
      );
    });
  });
}
