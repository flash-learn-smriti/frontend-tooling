import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';

/// Builds the board repository of a configured [board].
typedef BoardFor = BoardRepositoryInterface Function(BoardConfig board);
