import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:test/test.dart';

import 'support/throwing_board.dart';

const _config = BoardConfig(
  owner: 'Shakleen',
  number: 8,
  fields: {
    'status': 'Status',
    'priority': 'Priority',
    'size': 'Size',
    'estimate': 'Estimate',
    'start': 'Start date',
    'target': 'Target date',
  },
  statuses: {
    BoardStatus.backlog: 'Backlog',
    BoardStatus.draft: 'Draft',
    BoardStatus.ready: 'Ready',
    BoardStatus.inProgress: 'In progress',
    BoardStatus.inReview: 'In review',
    BoardStatus.done: 'Done',
  },
);

const _statusNames = [
  'Backlog',
  'Draft',
  'Ready',
  'In progress',
  'In review',
  'Done',
];

/// One `gh` call: its argv and, for `--input @INPUT` calls, the parsed body.
class _Call {
  _Call(this.args, this.body);

  final List<String> args;
  final Map<String, Object?>? body;

  String get query => '${body?['query'] ?? ''}';
  Map<String, Object?> get variables =>
      (body?['variables'] as Map?)?.cast<String, Object?>() ?? {};
  bool get isMutation => query.trimLeft().startsWith('mutation');
  bool has(String s) => query.contains(s);
}

/// A `gh` stand-in: reads each `--input` file while it exists, records the
/// call, and answers from [reply].
class _GhShell implements Shell {
  _GhShell(this.reply);

  final ProcResult Function(_Call call) reply;
  final calls = <_Call>[];

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const {},
    Duration? timeout,
    Settle? settle,
  }) async {
    final i = args.indexOf('--input');
    final body = i == -1
        ? null
        : jsonDecode(File(args[i + 1]).readAsStringSync())
              as Map<String, Object?>;
    final call = _Call(args, body);
    calls.add(call);
    return reply(call);
  }

  List<String> get mutations => [
    for (final c in calls)
      if (c.isMutation) RegExp(r'\{\s*(\w+)').firstMatch(c.query)!.group(1)!,
  ];
  Iterable<_Call> mutation(String name) =>
      calls.where((c) => c.isMutation && c.has(name));
}

String _projectJson({Set<String> without = const {}}) => jsonEncode({
  'data': {
    'repositoryOwner': {
      'projectV2': {
        'id': 'PVT_1',
        'fields': {
          'nodes': [
            {
              'id': 'F_STATUS',
              'name': 'Status',
              'options': [
                for (final n in _statusNames)
                  if (!without.contains(n)) {'id': 'st_$n', 'name': n},
              ],
            },
            {
              'id': 'F_PRIORITY',
              'name': 'Priority',
              'options': [
                for (final n in ['P0', 'P1', 'P2']) {'id': 'pr_$n', 'name': n},
              ],
            },
            {
              'id': 'F_SIZE',
              'name': 'Size',
              'options': [
                for (final n in ['XS', 'S', 'M', 'L', 'XL'])
                  {'id': 'sz_$n', 'name': n},
              ],
            },
            {'id': 'F_ESTIMATE', 'name': 'Estimate', 'dataType': 'NUMBER'},
            {'id': 'F_START', 'name': 'Start date', 'dataType': 'DATE'},
            {'id': 'F_TARGET', 'name': 'Target date', 'dataType': 'DATE'},
          ],
        },
      },
    },
  },
});

String _itemsJson({String? status, String? start, String? priority}) =>
    jsonEncode({
      'data': {
        'node': {
          'projectItems': {
            'nodes': [
              {
                'id': 'ITEM_1',
                'project': {'id': 'PVT_1'},
                'fieldValues': {
                  'nodes': [
                    <String, Object?>{},
                    if (status != null)
                      {
                        'name': status,
                        'field': {'name': 'Status'},
                      },
                    if (start != null)
                      {
                        'date': start,
                        'field': {'name': 'Start date'},
                      },
                    if (priority != null)
                      {
                        'name': priority,
                        'field': {'name': 'Priority'},
                      },
                  ],
                },
              },
            ],
          },
        },
      },
    });

const _noItems = '{"data":{"node":{"projectItems":{"nodes":[]}}}}';

/// A board whose item is [onBoard] (with [status] and [start]) and whose
/// Status field lacks [without].
_GhShell _shell({
  bool onBoard = true,
  String? status,
  String? start,
  String? priority,
  Set<String> without = const {},
}) => _GhShell((c) {
  if (c.args.contains('--jq')) return const ProcResult(0, 'NODE_7\n', '');
  if (c.has('projectV2(number')) {
    return ProcResult(0, _projectJson(without: without), '');
  }
  if (c.has('projectItems')) {
    return ProcResult(
      0,
      onBoard
          ? _itemsJson(status: status, start: start, priority: priority)
          : _noItems,
      '',
    );
  }
  if (c.has('addProjectV2ItemById')) {
    return const ProcResult(
      0,
      '{"data":{"addProjectV2ItemById":{"item":{"id":"ITEM_9"}}}}',
      '',
    );
  }
  return const ProcResult(0, '{"data":{}}', '');
});

void main() {
  test('ensureReady fails naming every missing Status option before any write (A23)', () async {
    final shell = _shell(without: {'Draft', 'In review'});
    final board = ThrowingBoard(shell, '/w', _config);
    await expectLater(
      board.ensureReady(),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('Smriti board is missing'),
            contains('Status option(s): Draft, In review'),
          ),
        ),
      ),
    );
    expect(shell.mutations, isEmpty);
  });

  test('ensureReady passes when all six statuses exist', () async {
    final shell = _shell();
    await ThrowingBoard(shell, '/w', _config).ensureReady();
    expect(shell.mutations, isEmpty);
  });

  test('ensureReady names missing Priority and Size options too', () async {
    final shell = _GhShell(
      (c) => ProcResult(
        0,
        _projectJson().replaceAll('"XL"', '"XXL"').replaceAll('"P2"', '"P9"'),
        '',
      ),
    );
    await expectLater(
      ThrowingBoard(shell, '/w', _config).ensureReady(),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('Priority option(s): P2'),
            contains('Size option(s): XL'),
          ),
        ),
      ),
    );
  });

  test('setStatus adds an issue that is not on the board, then sets its status (A30)', () async {
    final shell = _shell(onBoard: false);
    await ThrowingBoard(shell, '/w', _config).setStatus(7, BoardStatus.draft);

    expect(shell.mutations, [
      'addProjectV2ItemById',
      'updateProjectV2ItemFieldValue',
    ]);
    final add = shell.mutation('addProjectV2ItemById').single.variables;
    expect(add['project'], 'PVT_1');
    expect(add['content'], 'NODE_7');
    final update = shell
        .mutation('updateProjectV2ItemFieldValue')
        .single
        .variables;
    expect(update['item'], 'ITEM_9');
    expect(update['field'], 'F_STATUS');
    expect(update['value'], {'singleSelectOptionId': 'st_Draft'});
  });

  test(
    'setStatus on an item already on the board only updates the field',
    () async {
      final shell = _shell(status: 'Backlog');
      await ThrowingBoard(
        shell,
        '/w',
        _config,
      ).setStatus(7, BoardStatus.inProgress);

      expect(shell.mutations, ['updateProjectV2ItemFieldValue']);
      final update = shell
          .mutation('updateProjectV2ItemFieldValue')
          .single
          .variables;
      expect(update['item'], 'ITEM_1');
      expect(update['value'], {'singleSelectOptionId': 'st_In progress'});
    },
  );

  test('status reads the item Status and is null off the board', () async {
    expect(
      await ThrowingBoard(_shell(status: 'In review'), '/w', _config).status(7),
      BoardStatus.inReview,
    );
    expect(
      await ThrowingBoard(_shell(onBoard: false), '/w', _config).status(7),
      isNull,
    );
  });

  test('priority reads the item Priority and is null off the board', () async {
    expect(
      await ThrowingBoard(_shell(priority: 'P1'), '/w', _config).priority(7),
      'P1',
    );
    expect(
      await ThrowingBoard(_shell(onBoard: false), '/w', _config).priority(7),
      isNull,
    );
  });

  test('the item query reads only an issue\'s project items: PRs never go '
      'on the board', () async {
    final shell = _shell(status: 'Ready');
    await ThrowingBoard(shell, '/w', _config).status(7);
    final query = shell.calls.firstWhere((c) => c.has('projectItems')).query;
    expect(query, contains('... on Issue'));
    expect(query, isNot(contains('PullRequest')));
  });

  test('setFields writes priority, size, estimate and both dates', () async {
    final shell = _shell();
    await ThrowingBoard(shell, '/w', _config).setFields(
      7,
      priority: 'P1',
      size: 'M',
      estimate: 3,
      start: DateTime.utc(2026, 10, 5),
      target: DateTime.utc(2026, 10, 8),
    );

    final values = {
      for (final c in shell.mutation('updateProjectV2ItemFieldValue'))
        c.variables['field']: c.variables['value'],
    };
    expect(values, {
      'F_PRIORITY': {'singleSelectOptionId': 'pr_P1'},
      'F_SIZE': {'singleSelectOptionId': 'sz_M'},
      'F_ESTIMATE': {'number': 3},
      'F_START': {'date': '2026-10-05'},
      'F_TARGET': {'date': '2026-10-08'},
    });
  });

  test('setFields skips null arguments', () async {
    final shell = _shell();
    await ThrowingBoard(shell, '/w', _config).setFields(7, estimate: 2);
    expect(shell.mutation('updateProjectV2ItemFieldValue'), hasLength(1));
  });

  test(
    'startDate reads the item\'s Start date and is null when unset',
    () async {
      expect(
        await ThrowingBoard(
          _shell(start: '2026-10-05'),
          '/w',
          _config,
        ).startDate(7),
        DateTime.utc(2026, 10, 5),
      );
      expect(await ThrowingBoard(_shell(), '/w', _config).startDate(7), isNull);
      expect(
        await ThrowingBoard(_shell(onBoard: false), '/w', _config).startDate(7),
        isNull,
      );
    },
  );

  test(
    'a missing project scope is reported with the gh auth refresh hint',
    () async {
      final shell = _GhShell(
        (c) => const ProcResult(
          1,
          '',
          'error: your authentication token is missing required scopes [read:project]',
        ),
      );
      await expectLater(
        ThrowingBoard(shell, '/w', _config).ensureReady(),
        throwsA(
          isA<GateError>().having(
            (e) => e.message,
            'message',
            contains('gh auth refresh -h github.com -s read:project,project'),
          ),
        ),
      );
    },
  );
}
