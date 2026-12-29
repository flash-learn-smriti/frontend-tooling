import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:fpdart/fpdart.dart';

// quality-ignore: parameter-count — setFields takes the optional board fields by name, and each caller sets only some of them.

abstract interface class BoardRepositoryInterface {
  Future<Either<Failure, Unit>> ensureReady();

  Future<Either<Failure, BoardStatus?>> status(int issue);
  Future<Either<Failure, Unit>> setStatus(int issue, BoardStatus status);

  Future<Either<Failure, Unit>> setFields(
    int issue, {
    String? priority,
    String? size,
    int? estimate,
    DateTime? start,
    DateTime? target,
  });

  Future<Either<Failure, DateTime?>> startDate(int issue);

  Future<Either<Failure, String?>> priority(int issue);
}
