import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:fpdart/fpdart.dart';

/// The Smriti GitHub Projects board. Items are issues, named by their number;
/// PRs stay off it — they link to their issue instead.
abstract interface class BoardRepositoryInterface {
  /// Fails naming every option the board lacks; call it before the first
  /// write.
  Future<Either<Failure, Unit>> ensureReady();

  /// Null when the issue is not on the board.
  Future<Either<Failure, BoardStatus?>> status(int issue);
  Future<Either<Failure, Unit>> setStatus(int issue, BoardStatus status);

  /// Writes each non-null value; `null` arguments are skipped.
  Future<Either<Failure, Unit>> setFields(
    int issue, {
    String? priority,
    String? size,
    int? estimate,
    DateTime? start,
    DateTime? target,
  });

  /// The item's Start date; null when unset or not on the board.
  Future<Either<Failure, DateTime?>> startDate(int issue);

  /// The item's Priority option; null when unset or not on the board.
  Future<Either<Failure, String?>> priority(int issue);
}
