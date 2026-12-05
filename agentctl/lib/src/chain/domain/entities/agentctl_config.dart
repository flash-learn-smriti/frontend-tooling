import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:yaml/yaml.dart';

part 'agentctl_config.freezed.dart';

@freezed
abstract class AgentctlConfig with _$AgentctlConfig {
  const factory AgentctlConfig({
    required BoardConfig board,
    required int stepsPerDay,
  }) = _AgentctlConfig;
  const AgentctlConfig._();
}

Either<Failure, AgentctlConfig> parseAgentctlConfig(Object? root) {
  Object at(String dotted) {
    Object? node = root;
    for (final String key in dotted.split('.')) {
      node = node is YamlMap ? node[key] : null;
    }
    if (node == null) {
      throw _Missing(dotted);
    }
    return node;
  }

  try {
    return Right<Failure, AgentctlConfig>(
      AgentctlConfig(
        board: BoardConfig(
          owner: '${at('board.owner')}',
          number: at('board.number') as int,
          fields: <String, String>{
            for (final String k in boardFieldKeys)
              k: '${at('board.fields.$k')}',
          },
          statuses: <BoardStatus, String>{
            for (final MapEntry<String, BoardStatus> e
                in boardStatusKeys.entries)
              e.value: '${at('board.statuses.${e.key}')}',
          },
        ),
        stepsPerDay: at('steps_per_day') as int,
      ),
    );
  } on _Missing catch (e) {
    return Left<Failure, AgentctlConfig>(
      Failure.parse('tool/agentctl/config.yaml', 'missing ${e.key}'),
    );
  }
}

class _Missing implements Exception {
  const _Missing(this.key);

  final String key;
}
