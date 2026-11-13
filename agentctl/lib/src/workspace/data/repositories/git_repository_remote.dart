part of 'git_repository.dart';

extension on GitRepository {
  Future<Either<Failure, Unit>> _fetch() =>
      retry.runEither('git fetch', () async {
        final r = await ws.git(['fetch', '--prune', 'origin']);
        if (r.ok) return const Right(unit);
        return Left(
          Failure.gate(
            'git fetch --prune origin failed: ${r.stderr}',
            isTransient: transientText(r.output),
          ),
        );
      });

  /// `--force-with-lease` after a rollback; a rejected push is never retried.
  Future<Either<Failure, Unit>> _push(String branch, {required bool force}) =>
      retry.runEither('git push $branch', () async {
        final r = await ws.git([
          'push',
          if (force) '--force-with-lease',
          '-u',
          'origin',
          'HEAD:refs/heads/$branch',
        ]);
        if (r.ok) return const Right(unit);
        if (r.output.contains('rejected') || r.output.contains('stale info')) {
          return Left(Failure.gate('push to $branch rejected: ${r.output}'));
        }
        return Left(
          Failure.gate(
            'git push to $branch failed: ${r.output}',
            isTransient: transientText(r.output),
          ),
        );
      });
}
