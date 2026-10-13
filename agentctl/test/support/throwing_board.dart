import 'package:agentctl/src/config.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/github/data/repositories/board_repository.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/workspace.dart';

/// A [BoardRepository] that unwraps each `Either` with `orThrow()`, so tests
/// can call it with plain returns and thrown errors.
class ThrowingBoard {
  ThrowingBoard(Shell shell, String cwd, BoardConfig config)
    : _board = BoardRepository(Workspace(cwd, shell), config);

  final BoardRepository _board;

  Future<void> ensureReady() async {
    (await _board.ensureReady()).orThrow();
  }

  Future<BoardStatus?> status(int issue) => _board.status(issue).orThrow();

  Future<void> setStatus(int issue, BoardStatus status) async {
    (await _board.setStatus(issue, status)).orThrow();
  }

  Future<void> setFields(
    int issue, {
    String? priority,
    String? size,
    int? estimate,
    DateTime? start,
    DateTime? target,
  }) async {
    (await _board.setFields(
      issue,
      priority: priority,
      size: size,
      estimate: estimate,
      start: start,
      target: target,
    )).orThrow();
  }

  Future<DateTime?> startDate(int issue) => _board.startDate(issue).orThrow();

  Future<String?> priority(int issue) => _board.priority(issue).orThrow();
}
