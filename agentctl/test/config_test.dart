import 'dart:io';

import 'package:agentctl/src/config.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:test/test.dart';

const _yaml = '''
board:
  owner: Shakleen
  number: 8
  fields: {status: Status, priority: Priority, size: Size, estimate: Estimate, start: Start date, target: Target date}
  statuses: {backlog: Backlog, draft: Draft, ready: Ready, in_progress: In progress, in_review: In review, done: Done}
steps_per_day: 10
''';

void main() {
  late Directory dir;
  late Workspace ws;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_config_');
    ws = Workspace(dir.path, const IoShell());
  });
  tearDown(() => dir.deleteSync(recursive: true));

  void writeConfig(String yaml) => ws.write('tool/agentctl/config.yaml', yaml);

  test('loads the Smriti board and steps_per_day from config.yaml', () {
    writeConfig(_yaml);
    final config = AgentctlConfig.load(ws)!;
    expect(config.stepsPerDay, 10);
    expect(config.board.owner, 'Shakleen');
    expect(config.board.number, 8);
    expect(config.board.fields, {
      'status': 'Status',
      'priority': 'Priority',
      'size': 'Size',
      'estimate': 'Estimate',
      'start': 'Start date',
      'target': 'Target date',
    });
    expect(config.board.statuses[BoardStatus.draft], 'Draft');
    expect(config.board.statuses, hasLength(BoardStatus.values.length));
  });

  test('returns null when config.yaml is missing', () {
    expect(AgentctlConfig.load(ws), isNull);
  });

  test('fails naming a missing key', () {
    writeConfig(_yaml.replaceAll('steps_per_day: 10', ''));
    expect(
      () => AgentctlConfig.load(ws),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          'tool/agentctl/config.yaml: missing steps_per_day',
        ),
      ),
    );

    writeConfig(_yaml.replaceAll('draft: Draft, ', ''));
    expect(
      () => AgentctlConfig.load(ws),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          contains('board.statuses.draft'),
        ),
      ),
    );
  });

  test('maps in_progress and in_review to their option names', () {
    writeConfig(_yaml);
    final statuses = AgentctlConfig.load(ws)!.board.statuses;
    expect(statuses[BoardStatus.inProgress], 'In progress');
    expect(statuses[BoardStatus.inReview], 'In review');
  });
}
