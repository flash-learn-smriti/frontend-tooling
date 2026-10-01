import 'package:yaml/yaml.dart';

import 'result.dart';
import 'workspace.dart';

enum BoardStatus { backlog, draft, ready, inProgress, inReview, done }

const _configPath = 'tool/agentctl/config.yaml';

const _statusKeys = {
  'backlog': BoardStatus.backlog,
  'draft': BoardStatus.draft,
  'ready': BoardStatus.ready,
  'in_progress': BoardStatus.inProgress,
  'in_review': BoardStatus.inReview,
  'done': BoardStatus.done,
};

const _fieldKeys = [
  'status',
  'priority',
  'size',
  'estimate',
  'start',
  'target',
];

/// The Smriti GitHub Projects board: where it is and what its fields and
/// Status options are called.
class BoardConfig {
  const BoardConfig({
    required this.owner,
    required this.number,
    required this.fields,
    required this.statuses,
  });

  final String owner;
  final int number;

  /// `status`, `priority`, `size`, `estimate`, `start`, `target` → field name.
  final Map<String, String> fields;

  /// Status → its option name on the board.
  final Map<BoardStatus, String> statuses;
}

class AgentctlConfig {
  const AgentctlConfig({required this.board, required this.stepsPerDay});

  final BoardConfig board;
  final int stepsPerDay;

  /// Null when `tool/agentctl/config.yaml` is absent (no board writes then).
  static AgentctlConfig? load(Workspace ws) {
    if (!ws.exists(_configPath)) return null;
    final root = loadYaml(ws.read(_configPath));

    Object? at(String dotted) {
      Object? node = root;
      for (final key in dotted.split('.')) {
        node = node is YamlMap ? node[key] : null;
      }
      if (node == null) throw GateError('$_configPath: missing $dotted');
      return node;
    }

    return AgentctlConfig(
      board: BoardConfig(
        owner: '${at('board.owner')}',
        number: at('board.number') as int,
        fields: {for (final k in _fieldKeys) k: '${at('board.fields.$k')}'},
        statuses: {
          for (final e in _statusKeys.entries)
            e.value: '${at('board.statuses.${e.key}')}',
        },
      ),
      stepsPerDay: at('steps_per_day') as int,
    );
  }
}
