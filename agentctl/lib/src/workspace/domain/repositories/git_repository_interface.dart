import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';

abstract interface class GitRepositoryInterface {
  /// ponytail: the raw escape hatch for ad-hoc git calls.
  Future<Either<Failure, String>> out(List<String> args);

  /// ponytail: the raw escape hatch; a failing exit code is still a `Right`.
  Future<Either<Failure, ProcResult>> run(List<String> args, {String? cwd});

  Future<Either<Failure, String>> branch();

  Future<Either<Failure, String>> head();

  Future<Either<Failure, bool>> branchExists(String name);

  Future<Either<Failure, List<String>>> dirty();

  Future<Either<Failure, List<Change>>> changesSince(String rev);

  Future<Either<Failure, List<Change>>> uncommitted();

  Future<Either<Failure, List<Change>>> changesIn(String commit);

  Future<Either<Failure, List<Change>>> trackedChanges();

  Future<Either<Failure, List<Change>>> untracked();

  Future<Either<Failure, List<String>>> addedLines(
    String rev, {
    List<String>? dirs,
    bool Function(String path)? where,
  });

  Future<Either<Failure, String?>> findTrailerCommit(
    Map<String, String> trailers,
  );

  Future<Either<Failure, List<String>>> trailerCommits(
    Map<String, String> trailers,
  );

  Future<Either<Failure, List<TrailerCommit>>> commitsSince(String base);

  Future<Either<Failure, bool>> remoteBranchExists(String branch);

  Future<Either<Failure, bool>> isAncestor(String a, String b);

  Future<Either<Failure, MergeOutcome>> merge(
    String ref, {
    required String message,
  });

  Future<Either<Failure, Unit>> fetch();

  Future<Either<Failure, Unit>> push(String branch, {bool force = false});

  Future<Either<Failure, String>> topLevel();

  Future<Either<Failure, String?>> showFile(String rev, String path);

  Future<Either<Failure, List<String>>> listFiles(List<String> paths);

  Future<Either<Failure, String>> mergeBase(String a, String b);

  Future<Either<Failure, List<TrailerCommit>>> commitsOn(String rev);

  Future<Either<Failure, String?>> mainWorktree();

  Future<Either<Failure, String>> commonDir();

  Future<Either<Failure, String?>> configValue(String key);
}

typedef GitFor = GitRepositoryInterface Function(Workspace ws);
