import 'dart:convert';

import 'package:fpdart/fpdart.dart';

import '../../../core/failure.dart';
import '../../../workspace/domain/file_store.dart';
import '../../../workspace/domain/retry.dart';
import '../../../workspace/domain/shell.dart';
import '../../../workspace/domain/workspace.dart';
import '../../domain/entities/board_config.dart';
import '../../domain/repositories/board_repository_interface.dart';
import '../datasources/gh_command.dart';

const _priorities = ['P0', 'P1', 'P2'];
const _sizes = ['XS', 'S', 'M', 'L', 'XL'];

const _projectQuery = r'''
query($owner: String!, $number: Int!) {
  repositoryOwner(login: $owner) {
    ... on ProjectV2Owner {
      projectV2(number: $number) {
        id
        fields(first: 50) {
          nodes {
            ... on ProjectV2SingleSelectField { id name options { id name } }
            ... on ProjectV2Field { id name dataType }
          }
        }
      }
    }
  }
}''';

const _itemsQuery = r'''
query($node: ID!) {
  node(id: $node) {
    ... on Issue {
      projectItems(first: 20) {
        nodes {
          id
          project { id }
          fieldValues(first: 30) {
            nodes {
              ... on ProjectV2ItemFieldSingleSelectValue { name field { ... on ProjectV2FieldCommon { name } } }
              ... on ProjectV2ItemFieldDateValue { date field { ... on ProjectV2FieldCommon { name } } }
            }
          }
        }
      }
    }
  }
}''';

const _addMutation = r'''
mutation($project: ID!, $content: ID!) {
  addProjectV2ItemById(input: {projectId: $project, contentId: $content}) {
    item { id }
  }
}''';

const _updateMutation = r'''
mutation($project: ID!, $item: ID!, $field: ID!, $value: ProjectV2FieldValue!) {
  updateProjectV2ItemFieldValue(
    input: {projectId: $project, itemId: $item, fieldId: $field, value: $value}
  ) {
    projectV2Item { id }
  }
}''';

class _Field {
  _Field(this.id, this.options);

  final String id;

  /// Option name → id; empty for a number or date field.
  final Map<String, String> options;
}

class _Item {
  _Item(this.id, this.values);

  final String id;

  /// Field name → the single-select option name or the `YYYY-MM-DD` date.
  final Map<String, String> values;
}

/// Carries a [Failure] out of the helpers to [_guard].
class _Stop implements Exception {
  _Stop(this.failure);

  final Failure failure;
}

class BoardRepository implements BoardRepositoryInterface {
  BoardRepository(Workspace ws, this.config, {this.retry})
    : shell = ws.shell,
      cwd = ws.root,
      files = ws.files;

  final Shell shell;
  final String cwd;
  final FileStore files;
  final BoardConfig config;

  /// Retries an outage; none without one.
  final InfraRetry? retry;

  String? _projectId;
  Map<String, _Field>? _fields;

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() body) async {
    try {
      return right(await body());
    } on _Stop catch (e) {
      return left(e.failure);
    }
  }

  Never _fail(String text) => throw _Stop(Failure.gate(text));

  Future<String> _gh(List<String> args, {String? input}) async =>
      (await ghCommand(
        shell,
        cwd,
        args,
        input: input,
        retry: retry,
        files: files,
      )).getOrElse((f) => throw _Stop(f));

  Future<Map<String, Object?>> _graphql(
    String query,
    Map<String, Object?> variables,
  ) async {
    final String out;
    try {
      out = await _gh([
        'api',
        'graphql',
        '--input',
        '@INPUT',
      ], input: jsonEncode({'query': query, 'variables': variables}));
    } on _Stop catch (e) {
      final f = e.failure;
      final m = f.message.toLowerCase();
      if (f is GateFailure && m.contains('project') && m.contains('scope')) {
        _fail(
          '${f.message}\nThe gh token needs the project scope: '
          'gh auth refresh -h github.com -s read:project,project',
        );
      }
      rethrow;
    }
    return (jsonDecode(out) as Map<String, Object?>)['data']!
        as Map<String, Object?>;
  }

  Future<void> _load() async {
    if (_fields != null) return;
    final data = await _graphql(_projectQuery, {
      'owner': config.owner,
      'number': config.number,
    });
    final project =
        (data['repositoryOwner'] as Map?)?['projectV2']
            as Map<String, Object?>?;
    if (project == null) {
      _fail('Smriti board #${config.number} of ${config.owner} was not found');
    }
    _projectId = '${project['id']}';
    _fields = {
      for (final n
          in ((project['fields']! as Map)['nodes']! as List)
              .cast<Map<String, Object?>>())
        if (n['name'] != null)
          '${n['name']}': _Field('${n['id']}', {
            for (final o
                in ((n['options'] as List?) ?? const [])
                    .cast<Map<String, Object?>>())
              '${o['name']}': '${o['id']}',
          }),
    };
  }

  _Field _field(String key) {
    final name = config.fields[key]!;
    return _fields![name] ?? _fail('Smriti board has no "$name" field');
  }

  String _option(String key, String name) =>
      _field(key).options[name] ??
      _fail('Smriti board is missing ${config.fields[key]} option(s): $name');

  @override
  Future<Either<Failure, Unit>> ensureReady() => _guard(() async {
    await _load();
    final missing = <String>[];
    void check(String key, Iterable<String> wanted) {
      final name = config.fields[key]!;
      final field = _fields![name];
      final absent = [
        for (final w in wanted)
          if (field == null || !field.options.containsKey(w)) w,
      ];
      if (absent.isNotEmpty) {
        missing.add('$name option(s): ${absent.join(', ')}');
      }
    }

    check('status', config.statuses.values);
    check('priority', _priorities);
    check('size', _sizes);
    if (missing.isNotEmpty) {
      _fail('Smriti board is missing ${missing.join('; ')}');
    }
    return unit;
  });

  final _nodeIds = <int, String>{};

  // GraphQL bodies get no {owner}/{repo} substitution, so REST finds the id.
  Future<String> _nodeId(int issue) async => _nodeIds[issue] ??= await _gh([
    'api',
    'repos/{owner}/{repo}/issues/$issue',
    '--jq',
    '.node_id',
  ]);

  /// The issue's item on this board, null when it is not on it.
  Future<_Item?> _item(int issue) async {
    await _load();
    final node = await _nodeId(issue);
    final data = await _graphql(_itemsQuery, {'node': node});
    final items =
        (((data['node'] as Map?)?['projectItems'] as Map?)?['nodes'] as List?)
            ?.cast<Map<String, Object?>>() ??
        const [];
    for (final item in items) {
      if ((item['project']! as Map)['id'] != _projectId) continue;
      final values = <String, String>{};
      for (final v
          in ((item['fieldValues']! as Map)['nodes']! as List)
              .cast<Map<String, Object?>>()) {
        final field = (v['field'] as Map?)?['name'];
        final value = v['name'] ?? v['date'];
        if (field != null && value != null) values['$field'] = '$value';
      }
      return _Item('${item['id']}', values);
    }
    return null;
  }

  Future<String> _itemId(int issue) async {
    final existing = await _item(issue);
    if (existing != null) return existing.id;
    final node = await _nodeId(issue);
    final data = await _graphql(_addMutation, {
      'project': _projectId,
      'content': node,
    });
    return '${((data['addProjectV2ItemById']! as Map)['item']! as Map)['id']}';
  }

  Future<void> _write(
    String item,
    String fieldKey,
    Map<String, Object?> value,
  ) async {
    await _graphql(_updateMutation, {
      'project': _projectId,
      'item': item,
      'field': _field(fieldKey).id,
      'value': value,
    });
  }

  String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Future<Either<Failure, BoardStatus?>> status(int issue) => _guard(() async {
    final name = (await _item(issue))?.values[config.fields['status']];
    for (final e in config.statuses.entries) {
      if (e.value == name) return e.key;
    }
    return null;
  });

  @override
  Future<Either<Failure, Unit>> setStatus(int issue, BoardStatus status) =>
      _guard(() async {
        await _load();
        final option = _option('status', config.statuses[status]!);
        await _write(await _itemId(issue), 'status', {
          'singleSelectOptionId': option,
        });
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> setFields(
    int issue, {
    String? priority,
    String? size,
    int? estimate,
    DateTime? start,
    DateTime? target,
  }) => _guard(() async {
    if ([priority, size, estimate, start, target].every((v) => v == null)) {
      return unit;
    }
    await _load();
    final item = await _itemId(issue);
    if (priority != null) {
      await _write(item, 'priority', {
        'singleSelectOptionId': _option('priority', priority),
      });
    }
    if (size != null) {
      await _write(item, 'size', {
        'singleSelectOptionId': _option('size', size),
      });
    }
    if (estimate != null) await _write(item, 'estimate', {'number': estimate});
    if (start != null) await _write(item, 'start', {'date': _date(start)});
    if (target != null) await _write(item, 'target', {'date': _date(target)});
    return unit;
  });

  @override
  Future<Either<Failure, DateTime?>> startDate(int issue) => _guard(() async {
    final v = (await _item(issue))?.values[config.fields['start']];
    return v == null ? null : DateTime.parse('${v}T00:00:00Z');
  });

  @override
  Future<Either<Failure, String?>> priority(int issue) => _guard(
    () async => (await _item(issue))?.values[config.fields['priority']],
  );
}
