import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

class FakeBoard extends Fake implements BoardRepositoryInterface {
  final Map<int, BoardStatus> statuses = <int, BoardStatus>{};

  final Map<int, Map<String, Object?>> fields = <int, Map<String, Object?>>{};

  final Set<BoardStatus> options = <BoardStatus>{...BoardStatus.values};
  final Map<int, DateTime> startDates = <int, DateTime>{};

  final Map<int, String> priorities = <int, String>{};
  final List<String> events = <String>[];

  @override
  Future<Either<Failure, Unit>> ensureReady() async {
    events.add('ensureReady');
    final List<String> missing = <String>[
      for (final BoardStatus s in BoardStatus.values)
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
    final Map<String, Object?> f = fields.putIfAbsent(
      issue,
      () => <String, Object?>{},
    );
    if (priority != null) {
      f['priority'] = priority;
    }
    if (size != null) {
      f['size'] = size;
    }
    if (estimate != null) {
      f['estimate'] = estimate;
    }
    if (start != null) {
      f['start'] = start;
      startDates[issue] = start;
    }
    if (target != null) {
      f['target'] = target;
    }
    return right(unit);
  }

  @override
  Future<Either<Failure, DateTime?>> startDate(int issue) async =>
      right(startDates[issue]);

  @override
  Future<Either<Failure, String?>> priority(int issue) async =>
      right(priorities[issue]);
}
