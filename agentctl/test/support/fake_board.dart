import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

/// The in-memory [BoardRepositoryInterface] of the tests. Every write is logged in [events].
class FakeBoard extends Fake implements BoardRepositoryInterface {
  /// Issue → its Status; an issue absent here is not on the board.
  final statuses = <int, BoardStatus>{};

  /// Issue → the planning fields written by [setFields].
  final fields = <int, Map<String, Object?>>{};

  /// Status options the board has; drop one to simulate a missing `Draft`.
  final options = <BoardStatus>{...BoardStatus.values};
  final startDates = <int, DateTime>{};

  /// Item → its Priority option.
  final priorities = <int, String>{};
  final events = <String>[];

  @override
  Future<Either<Failure, Unit>> ensureReady() async {
    events.add('ensureReady');
    final missing = [
      for (final s in BoardStatus.values)
        if (!options.contains(s)) s.name,
    ];
    if (missing.isNotEmpty) {
      return left(
        Failure.gate('Smriti board is missing Status option(s): $missing'),
      );
    }
    return right(unit);
  }

  @override
  Future<Either<Failure, BoardStatus?>> status(int issue) async =>
      right(statuses[issue]);

  @override
  Future<Either<Failure, Unit>> setStatus(int issue, BoardStatus status) async {
    events.add('setStatus $issue ${status.name}');
    statuses[issue] = status;
    return right(unit);
  }

  @override
  Future<Either<Failure, Unit>> setFields(
    int issue, {
    String? priority,
    String? size,
    int? estimate,
    DateTime? start,
    DateTime? target,
  }) async {
    events.add('setFields $issue');
    final f = fields.putIfAbsent(issue, () => {});
    if (priority != null) f['priority'] = priority;
    if (size != null) f['size'] = size;
    if (estimate != null) f['estimate'] = estimate;
    if (start != null) {
      f['start'] = start;
      startDates[issue] = start;
    }
    if (target != null) f['target'] = target;
    return right(unit);
  }

  @override
  Future<Either<Failure, DateTime?>> startDate(int issue) async =>
      right(startDates[issue]);

  @override
  Future<Either<Failure, String?>> priority(int issue) async =>
      right(priorities[issue]);
}
