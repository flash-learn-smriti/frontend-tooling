import 'dart:convert';

import '../config.dart';
import '../result.dart';
import '../shell.dart';
import 'github.dart';
import 'retry.dart';

/// The Smriti GitHub Projects board. Items are issues, named by their number;
/// PRs stay off it — they link to their issue instead.
abstract interface class Board {
  /// Throws [GateError] naming every option the board lacks; call it before
  /// the first write.
  Future<void> ensureReady();

  /// Null when the issue is not on the board.
  Future<BoardStatus?> status(int issue);
  Future<void> setStatus(int issue, BoardStatus status);

  /// Writes each non-null value; `null` arguments are skipped.
  Future<void> setFields(
    int issue, {
    String? priority,
    String? size,
    int? estimate,
    DateTime? start,
    DateTime? target,
  });

  /// The item's Start date; null when unset or not on the board.
  Future<DateTime?> startDate(int issue);

  /// The item's Priority option; null when unset or not on the board.
  Future<String?> priority(int issue);
}

const _priorities = ['P0', 'P1', 'P2'];
const _sizes = ['XS', 'S', 'M', 'L', 'XL'];

const _projectQuery = r'''
query($owner: String!, $number: Int!) {
  user(login: $owner) {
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

class GhBoard implements Board {
  GhBoard(this.shell, this.cwd, this.config, {this.retry});

  final Shell shell;
  final String cwd;
  final BoardConfig config;

  /// Retries an outage; none without one.
  final InfraRetry? retry;

  String? _projectId;
  Map<String, _Field>? _fields;

  Future<Map<String, Object?>> _graphql(
    String query,
    Map<String, Object?> variables,
  ) async {
    final String out;
    try {
      out = await runGh(
        shell,
        cwd,
        ['api', 'graphql', '--input', '@INPUT'],
        input: jsonEncode({'query': query, 'variables': variables}),
        retry: retry,
      );
    } on GateError catch (e) {
      final m = e.message.toLowerCase();
      if (m.contains('project') && m.contains('scope')) {
        throw GateError(
          '${e.message}\nThe gh token needs the project scope: '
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
        (data['user']! as Map)['projectV2'] as Map<String, Object?>?;
    if (project == null) {
      throw GateError(
        'Smriti board #${config.number} of ${config.owner} was not found',
      );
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
    return _fields![name] ??
        (throw GateError('Smriti board has no "$name" field'));
  }

  String _option(String key, String name) =>
      _field(key).options[name] ??
      (throw GateError(
        'Smriti board is missing ${config.fields[key]} option(s): $name',
      ));

  @override
  Future<void> ensureReady() async {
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
      throw GateError('Smriti board is missing ${missing.join('; ')}');
    }
  }

  final _nodeIds = <int, String>{};

  // GraphQL bodies get no {owner}/{repo} substitution, so REST finds the id.
  Future<String> _nodeId(int issue) async => _nodeIds[issue] ??= await runGh(
    shell,
    cwd,
    ['api', 'repos/{owner}/{repo}/issues/$issue', '--jq', '.node_id'],
    retry: retry,
  );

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
  Future<BoardStatus?> status(int issue) async {
    final name = (await _item(issue))?.values[config.fields['status']];
    for (final e in config.statuses.entries) {
      if (e.value == name) return e.key;
    }
    return null;
  }

  @override
  Future<void> setStatus(int issue, BoardStatus status) async {
    await _load();
    final option = _option('status', config.statuses[status]!);
    await _write(await _itemId(issue), 'status', {
      'singleSelectOptionId': option,
    });
  }

  @override
  Future<void> setFields(
    int issue, {
    String? priority,
    String? size,
    int? estimate,
    DateTime? start,
    DateTime? target,
  }) async {
    if ([priority, size, estimate, start, target].every((v) => v == null)) {
      return;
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
  }

  @override
  Future<DateTime?> startDate(int issue) async {
    final v = (await _item(issue))?.values[config.fields['start']];
    return v == null ? null : DateTime.parse('${v}T00:00:00Z');
  }

  @override
  Future<String?> priority(int issue) async =>
      (await _item(issue))?.values[config.fields['priority']];
}
