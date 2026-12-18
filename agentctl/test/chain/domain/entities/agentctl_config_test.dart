import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const String _kFields =
    '{status: Status, priority: Priority, size: Size, estimate: Estimate, '
    'start: Start date, target: Target date}';
const String _kAllStatuses =
    '{backlog: Backlog, draft: Draft, ready: Ready, '
    'in_progress: In progress, in_review: In review, done: Done}';

const String _kYaml =
    '''
board:
  owner: Shakleen
  number: 8
  fields: $_kFields
  statuses: $_kAllStatuses
steps_per_day: 10
''';

const String _kNoOwner =
    '''
board:
  number: 8
  fields: $_kFields
  statuses: $_kAllStatuses
steps_per_day: 10
''';

const String _kNoInReview =
    '''
board:
  owner: Shakleen
  number: 8
  fields: $_kFields
  statuses: {backlog: Backlog, draft: Draft, ready: Ready, in_progress: In progress, done: Done}
steps_per_day: 10
''';

const String _kNoSteps =
    '''
board:
  owner: Shakleen
  number: 8
  fields: $_kFields
  statuses: $_kAllStatuses
''';

String? _failure(String yaml) =>
    parseAgentctlConfig(loadYaml(yaml))
        .match((Failure f) => f.message, (_) => null);

void main() {
  test('parseAgentctlConfig of the committed config.yaml gives owner, number, fields, statuses (A11)', () {
    final AgentctlConfig config = parseAgentctlConfig(
      loadYaml(File('config.yaml').readAsStringSync()),
    ).getOrElse((Failure f) => throw StateError(f.message));

    expect(config.board.owner, 'flash-learn-smriti');
    expect(config.board.number, 1);
    expect(config.board.fields, <String, String>{
      'status': 'Status',
      'priority': 'Priority',
      'size': 'Size',
      'estimate': 'Estimate',
      'start': 'Start date',
      'target': 'Target date',
    });
    expect(config.board.statuses, <BoardStatus, String>{
      BoardStatus.backlog: 'Backlog',
      BoardStatus.draft: 'Draft',
      BoardStatus.ready: 'Ready',
      BoardStatus.inProgress: 'In progress',
      BoardStatus.inReview: 'In review',
      BoardStatus.done: 'Done',
    });
    expect(config.stepsPerDay, 10);
  });

  test("a missing board.owner fails with 'tool/agentctl/config.yaml: "
      "missing board.owner' (A11)", () {
    expect(
      _failure(_kNoOwner),
      'tool/agentctl/config.yaml: missing board.owner',
    );
  });

  test('a missing board.statuses.in_review and a missing steps_per_day fail '
      'naming the dotted key (A11)', () {
    expect(
      _failure(_kNoInReview),
      'tool/agentctl/config.yaml: missing board.statuses.in_review',
    );
    expect(
      _failure(_kNoSteps),
      'tool/agentctl/config.yaml: missing steps_per_day',
    );
  });

  test('AgentctlConfig.load is null without a file and parses through the '
      'shim with one (A11)', () {
    final Directory dir = Directory.systemTemp.createTempSync(
      'agentctl_config_',
    );
    addTearDown(() => dir.deleteSync(recursive: true));
    final Workspace ws = Workspace(
      dir.path,
      const IoShell(),
      files: const IoFileStore(),
    );

    AgentctlConfig? load() =>
        ConfigRepository(ws.abs('tool/agentctl/config.yaml')).board().orThrow();
    expect(load(), isNull);

    ws.write('tool/agentctl/config.yaml', _kYaml);
    final AgentctlConfig config = load()!;
    expect(config.board.owner, 'Shakleen');
    expect(config.board.number, 8);
    expect(config.stepsPerDay, 10);
  });
}
