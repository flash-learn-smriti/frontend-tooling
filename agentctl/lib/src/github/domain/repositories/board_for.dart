import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';

typedef BoardFor = BoardRepositoryInterface Function(BoardConfig board);
