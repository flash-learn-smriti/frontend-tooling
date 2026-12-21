import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:test/test.dart';

import '../../../support/throwing_board.dart';

const BoardConfig _kConfig = BoardConfig(
  owner: 'Shakleen',
  number: 8,
  fields: <String, String>{
    'status': 'Status',
    'priority': 'Priority',
    'size': 'Size',
    'estimate': 'Estimate',
    'start': 'Start date',
    'target': 'Target date',
  },
  statuses: <BoardStatus, String>{
    BoardStatus.backlog: 'Backlog',
    BoardStatus.draft: 'Draft',
    BoardStatus.ready: 'Ready',
    BoardStatus.inProgress: 'In progress',
    BoardStatus.inReview: 'In review',
    BoardStatus.done: 'Done',
  },
);

const List<String> _kStatusNames = <String>[
  'Backlog',
  'Draft',
  'Ready',
  'In progress',
  'In review',
  'Done',
];

class _Call {
  _Call(this.args, this.body);

  final List<String> args;
  final Map<String, Object?>? body;

  String get query => '${body?['query'] ?? ''}';
  Map<String, Object?> get variables =>
      (body?['variables'] as Map<Object?, Object?>?)?.cast<String, Object?>() ??
      <String, Object?>{};
  bool get isMutation => query.trimLeft().startsWith('mutation');
  bool has(String s) => query.contains(s);
}

class _GhShell implements Shell {
  _GhShell(this.reply);

  final ProcResult Function(_Call call) reply;
  final List<_Call> calls = <_Call>[];

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) async {
    final int i = args.indexOf('--input');
    final Map<String, Object?>? body = i == -1
        ? null
        : jsonDecode(File(args[i + 1]).readAsStringSync())
              as Map<String, Object?>;
    final _Call call = _Call(args, body);
    calls.add(call);
    return reply(call);
  }

  List<String> get mutations => <String>[
    for (final _Call c in calls)
      if (c.isMutation) RegExp(r'\{\s*(\w+)').firstMatch(c.query)!.group(1)!,
  ];
  Iterable<_Call> mutation(String name) =>
      calls.where((_Call c) => c.isMutation && c.has(name));
}

String _projectJson({Set<String> without = const <String>{}}) =>
    jsonEncode(<String, Map<String, Map<String, Map<String, Object>>>>{
      'data': <String, Map<String, Map<String, Object>>>{
        'repositoryOwner': <String, Map<String, Object>>{
          'projectV2': <String, Object>{
            'id': 'PVT_1',
            'fields': <String, List<Map<String, Object>>>{
              'nodes': <Map<String, Object>>[
                <String, Object>{
                  'id': 'F_STATUS',
                  'name': 'Status',
                  'options': <Map<String, String>>[
                    for (final String n in _kStatusNames)
                      if (!without.contains(n))
                        <String, String>{'id': 'st_$n', 'name': n},
                  ],
                },
                <String, Object>{
                  'id': 'F_PRIORITY',
                  'name': 'Priority',
                  'options': <Map<String, String>>[
                    for (final String n in <String>['P0', 'P1', 'P2'])
                      <String, String>{'id': 'pr_$n', 'name': n},
                  ],
                },
                <String, Object>{
                  'id': 'F_SIZE',
                  'name': 'Size',
                  'options': <Map<String, String>>[
                    for (final String n in <String>['XS', 'S', 'M', 'L', 'XL'])
                      <String, String>{'id': 'sz_$n', 'name': n},
                  ],
                },
                <String, String>{
                  'id': 'F_ESTIMATE',
                  'name': 'Estimate',
                  'dataType': 'NUMBER',
                },
                <String, String>{
                  'id': 'F_START',
                  'name': 'Start date',
                  'dataType': 'DATE',
                },
                <String, String>{
                  'id': 'F_TARGET',
                  'name': 'Target date',
                  'dataType': 'DATE',
                },
              ],
            },
          },
        },
      },
    });

String _itemsJson({
  String? status,
  String? start,
  String? priority,
}) => jsonEncode(
  <String, Map<String, Map<String, Map<String, List<Map<String, Object>>>>>>{
    'data': <String, Map<String, Map<String, List<Map<String, Object>>>>>{
      'node': <String, Map<String, List<Map<String, Object>>>>{
        'projectItems': <String, List<Map<String, Object>>>{
          'nodes': <Map<String, Object>>[
            <String, Object>{
              'id': 'ITEM_1',
              'project': <String, String>{'id': 'PVT_1'},
              'fieldValues': <String, List<Map<String, Object?>>>{
                'nodes': <Map<String, Object?>>[
                  <String, Object?>{},
                  if (status != null)
                    <String, Object>{
                      'name': status,
                      'field': <String, String>{'name': 'Status'},
                    },
                  if (start != null)
                    <String, Object>{
                      'date': start,
                      'field': <String, String>{'name': 'Start date'},
                    },
                  if (priority != null)
                    <String, Object>{
                      'name': priority,
                      'field': <String, String>{'name': 'Priority'},
                    },
                ],
              },
            },
          ],
        },
      },
    },
  },
);

const String _kNoItems = '{"data":{"node":{"projectItems":{"nodes":[]}}}}';

_GhShell _shell({
  bool onBoard = true,
  String? status,
  String? start,
  String? priority,
  Set<String> without = const <String>{},
}) => _GhShell((_Call c) {
  if (c.args.contains('--jq')) {
    return const ProcResult(0, 'NODE_7\n', '');
  }
  if (c.has('projectV2(number')) {
    return ProcResult(0, _projectJson(without: without), '');
  }
  if (c.has('projectItems')) {
    return ProcResult(
      0,
      onBoard
          ? _itemsJson(status: status, start: start, priority: priority)
          : _kNoItems,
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
    final _GhShell shell = _shell(without: <String>{'Draft', 'In review'});
    final ThrowingBoard board = ThrowingBoard(shell, '/w', _kConfig);
    await expectLater(
      board.ensureReady(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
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
    final _GhShell shell = _shell();
    await ThrowingBoard(shell, '/w', _kConfig).ensureReady();
    expect(shell.mutations, isEmpty);
  });

  test('ensureReady names missing Priority and Size options too', () async {
    final _GhShell shell = _GhShell(
      (_Call c) => ProcResult(
        0,
        _projectJson().replaceAll('"XL"', '"XXL"').replaceAll('"P2"', '"P9"'),
        '',
      ),
    );
    await expectLater(
      ThrowingBoard(shell, '/w', _kConfig).ensureReady(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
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
    final _GhShell shell = _shell(onBoard: false);
    await ThrowingBoard(shell, '/w', _kConfig).setStatus(7, BoardStatus.draft);

    expect(shell.mutations, <String>[
      'addProjectV2ItemById',
      'updateProjectV2ItemFieldValue',
    ]);
    final Map<String, Object?> add = shell
        .mutation('addProjectV2ItemById')
        .single
        .variables;
    expect(add['project'], 'PVT_1');
    expect(add['content'], 'NODE_7');
    final Map<String, Object?> update = shell
        .mutation('updateProjectV2ItemFieldValue')
        .single
        .variables;
    expect(update['item'], 'ITEM_9');
    expect(update['field'], 'F_STATUS');
    expect(update['value'], <String, String>{
      'singleSelectOptionId': 'st_Draft',
    });
  });

  test(
    'setStatus on an item already on the board only updates the field',
    () async {
      final _GhShell shell = _shell(status: 'Backlog');
      await ThrowingBoard(
        shell,
        '/w',
        _kConfig,
      ).setStatus(7, BoardStatus.inProgress);

      expect(shell.mutations, <String>['updateProjectV2ItemFieldValue']);
      final Map<String, Object?> update = shell
          .mutation('updateProjectV2ItemFieldValue')
          .single
          .variables;
      expect(update['item'], 'ITEM_1');
      expect(update['value'], <String, String>{
        'singleSelectOptionId': 'st_In progress',
      });
    },
  );

  test('status reads the item Status and is null off the board', () async {
    expect(
      await ThrowingBoard(
        _shell(status: 'In review'),
        '/w',
        _kConfig,
      ).status(7),
      BoardStatus.inReview,
    );
    expect(
      await ThrowingBoard(_shell(onBoard: false), '/w', _kConfig).status(7),
      isNull,
    );
  });

  test('priority reads the item Priority and is null off the board', () async {
    expect(
      await ThrowingBoard(_shell(priority: 'P1'), '/w', _kConfig).priority(7),
      'P1',
    );
    expect(
      await ThrowingBoard(_shell(onBoard: false), '/w', _kConfig).priority(7),
      isNull,
    );
  });

  test("the item query reads only an issue's project items: PRs never go "
      'on the board', () async {
    final _GhShell shell = _shell(status: 'Ready');
    await ThrowingBoard(shell, '/w', _kConfig).status(7);
    final String query = shell.calls
        .firstWhere((_Call c) => c.has('projectItems'))
        .query;
    expect(query, contains('... on Issue'));
    expect(query, isNot(contains('PullRequest')));
  });

  test('setFields writes priority, size, estimate and both dates', () async {
    final _GhShell shell = _shell();
    await ThrowingBoard(shell, '/w', _kConfig).setFields(
      7,
      priority: 'P1',
      size: 'M',
      estimate: 3,
      start: DateTime.utc(2026, 10, 5),
      target: DateTime.utc(2026, 10, 8),
    );

    final Map<Object?, Object?> values = <Object?, Object?>{
      for (final _Call c in shell.mutation('updateProjectV2ItemFieldValue'))
        c.variables['field']: c.variables['value'],
    };
    expect(values, <String, Map<String, Object>>{
      'F_PRIORITY': <String, String>{'singleSelectOptionId': 'pr_P1'},
      'F_SIZE': <String, String>{'singleSelectOptionId': 'sz_M'},
      'F_ESTIMATE': <String, int>{'number': 3},
      'F_START': <String, String>{'date': '2026-10-05'},
      'F_TARGET': <String, String>{'date': '2026-10-08'},
    });
  });

  test('setFields skips null arguments', () async {
    final _GhShell shell = _shell();
    await ThrowingBoard(shell, '/w', _kConfig).setFields(7, estimate: 2);
    expect(shell.mutation('updateProjectV2ItemFieldValue'), hasLength(1));
  });

  test(
    "startDate reads the item's Start date and is null when unset",
    () async {
      expect(
        await ThrowingBoard(
          _shell(start: '2026-10-05'),
          '/w',
          _kConfig,
        ).startDate(7),
        DateTime.utc(2026, 10, 5),
      );
      expect(
        await ThrowingBoard(_shell(), '/w', _kConfig).startDate(7),
        isNull,
      );
      expect(
        await ThrowingBoard(
          _shell(onBoard: false),
          '/w',
          _kConfig,
        ).startDate(7),
        isNull,
      );
    },
  );

  test(
    'a missing project scope is reported with the gh auth refresh hint',
    () async {
      final _GhShell shell = _GhShell(
        (_Call c) => const ProcResult(
          1,
          '',
          'error: your authentication token is missing required scopes [read:project]',
        ),
      );
      await expectLater(
        ThrowingBoard(shell, '/w', _kConfig).ensureReady(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            contains('gh auth refresh -h github.com -s read:project,project'),
          ),
        ),
      );
    },
  );
}
