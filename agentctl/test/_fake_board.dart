import 'package:agentctl/src/config.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/orchestrator/board.dart';

/// The in-memory [Board] of the tests. Every write is logged in [events].
class FakeBoard implements Board {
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
  Future<void> ensureReady() async {
    events.add('ensureReady');
    final missing = [
      for (final s in BoardStatus.values)
        if (!options.contains(s)) s.name,
    ];
    if (missing.isNotEmpty) {
      throw GateError('Smriti board is missing Status option(s): $missing');
    }
  }

  @override
  Future<BoardStatus?> status(int issue) async => statuses[issue];

  @override
  Future<void> setStatus(int issue, BoardStatus status) async {
    events.add('setStatus $issue ${status.name}');
    statuses[issue] = status;
  }

  @override
  Future<void> setFields(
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
  }

  @override
  Future<DateTime?> startDate(int issue) async => startDates[issue];

  @override
  Future<String?> priority(int issue) async => priorities[issue];
}
