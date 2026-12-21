part of 'git_repository.dart';

extension on GitRepository {
  Future<Either<Failure, Unit>> _fetch() => retry.runEither(
    'git fetch',
    () async {
      final ProcResult r = await ws.git(<String>['fetch', '--prune', 'origin']);
      if (r.ok) {
        return const Right<Failure, Unit>(unit);
      }
      return Left<Failure, Unit>(
        Failure.gate(
          'git fetch --prune origin failed: ${r.stderr}',
          isTransient: transientText(r.output),
        ),
      );
    },
  );

  Future<Either<Failure, Unit>> _push(String branch, {required bool force}) =>
      retry.runEither('git push $branch', () async {
        final ProcResult r = await ws.git(<String>[
          'push',
          if (force) '--force-with-lease',
          '-u',
          'origin',
          'HEAD:refs/heads/$branch',
        ]);
        if (r.ok) {
          return const Right<Failure, Unit>(unit);
        }
        if (r.output.contains('rejected') || r.output.contains('stale info')) {
          return Left<Failure, Unit>(
            Failure.gate('push to $branch rejected: ${r.output}'),
          );
        }
        return Left<Failure, Unit>(
          Failure.gate(
            'git push to $branch failed: ${r.output}',
            isTransient: transientText(r.output),
          ),
        );
      });
}
