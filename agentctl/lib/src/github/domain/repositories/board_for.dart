import 'package:agentctl/src/core/provide.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';

typedef BoardFor = BoardRepositoryInterface Function(BoardConfig board);

class BoardForProvider extends Provide<BoardFor> {
  const BoardForProvider(super.look);
}
