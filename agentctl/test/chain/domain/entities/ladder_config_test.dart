import 'dart:io';

import 'package:agentctl/src/agents/domain/roles.dart' as defs;
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _p = 'tool/agentctl/config.yaml';

const _committedLadder = '''
ladder:
  - {model: sonnet, effort: low}
  - {model: sonnet, effort: medium}
  - {model: sonnet, effort: high}
  - {model: opus, effort: medium}
  - {model: opus, effort: high}
''';

final _ladderRoles = [
  for (final r in defs.roles.values)
    if (r.onLadder) r.name,
].join(', ');

Object? _node(String yaml, String key) => (loadYaml(yaml) as YamlMap?)?[key];

List<String> _show(List<defs.Rung> rungs) => [
  for (final r in rungs) '${r.number} ${r.model} ${r.effort}',
];

Failure? _failure<T>(Either<Failure, T> result) =>
    result.match((f) => f, (_) => null);

T _value<T>(Either<Failure, T> result) =>
    result.match((f) => throw StateError(f.message), (v) => v);

void main() {
  test("parseLadder of null is today's five rungs and of config.yaml's list "
      'is the same rungs numbered from 1 (A11)', () {
    const today = [
      '1 sonnet low',
      '2 sonnet medium',
      '3 sonnet high',
      '4 opus medium',
      '5 opus high',
    ];
    expect(_show(_value(parseLadder(null))), today);
    expect(
      _show(_value(parseLadder(_node(_committedLadder, 'ladder')))),
      today,
    );
    expect(
      _show(
        _value(
          parseLadder(
            _node('ladder: [{model: haiku, effort: high}]', 'ladder'),
          ),
        ),
      ),
      ['1 haiku high'],
    );
  });

  test('an empty or non-list ladder, a bad model or effort, and an entry '
      'without both fail word for word (A11)', () {
    const cases = {
      'ladder: x': 'ladder must be a non-empty list',
      'ladder: []': 'ladder must be a non-empty list',
      'ladder: [x]': 'ladder[0] needs a model and an effort',
      'ladder: [{model: gpt, effort: low}]':
          'ladder[0].model must be one of haiku, sonnet, opus',
      'ladder: [{model: sonnet, effort: max}]':
          'ladder[0].effort must be one of low, medium, high',
      'ladder: [{model: sonnet}]':
          'ladder[0].effort must be one of low, medium, high',
      'ladder: [{model: sonnet, effort: low}, {effort: low}]':
          'ladder[1].model must be one of haiku, sonnet, opus',
    };
    for (final MapEntry(key: yaml, value: reason) in cases.entries) {
      final failure = _failure(parseLadder(_node(yaml, 'ladder')));
      expect(failure, Failure.parse(_p, reason), reason: yaml);
      expect(failure?.message, '$_p: $reason', reason: yaml);
    }
  });

  test('parseRoles of null is empty; a non-map, a non-ladder role and a role '
      'without rungs fail word for word (A11)', () {
    expect(_value(parseRoles(null, 5)), isEmpty);
    expect(
      _value(parseRoles(_node('roles: {fixer: {max_rung: 2}}', 'roles'), 5)),
      {'fixer': const RoleRungs(max: 2)},
    );
    final cases = {
      'roles: [x]': 'roles is not a map',
      'roles: {planner: {start_rung: 1}}':
          'roles.planner is not a ladder role ($_ladderRoles)',
      'roles: {fixer: x}': 'roles.fixer needs start_rung and/or max_rung',
    };
    for (final MapEntry(key: yaml, value: reason) in cases.entries) {
      final failure = _failure(parseRoles(_node(yaml, 'roles'), 5));
      expect(failure, Failure.parse(_p, reason), reason: yaml);
      expect(failure?.message, '$_p: $reason', reason: yaml);
    }
  });

  test('a rung outside 1..rungCount and a start beyond its max fail word for '
      'word (A11)', () {
    const cases = {
      'roles: {fixer: {start_rung: 0}}':
          'roles.fixer.start_rung must be a rung from 1 to 3',
      'roles: {fixer: {max_rung: 4}}':
          'roles.fixer.max_rung must be a rung from 1 to 3',
      'roles: {fixer: {max_rung: x}}':
          'roles.fixer.max_rung must be a rung from 1 to 3',
      'roles: {fixer: {start_rung: 3, max_rung: 2}}':
          'roles.fixer start_rung 3 is beyond its max_rung 2',
      'roles: {fixer: {max_rung: 1, start_rung: 2}}':
          'roles.fixer start_rung 2 is beyond its max_rung 1',
    };
    for (final MapEntry(key: yaml, value: reason) in cases.entries) {
      final failure = _failure(parseRoles(_node(yaml, 'roles'), 3));
      expect(failure, Failure.parse(_p, reason), reason: yaml);
      expect(failure?.message, '$_p: $reason', reason: yaml);
    }
    expect(
      _value(parseRoles(_node('roles: {fixer: {start_rung: 2}}', 'roles'), 3)),
      {'fixer': const RoleRungs(start: 2)},
    );
  });

  test('startRung and maxRung fall back to 1 and the rung count (A11)', () {
    const none = LadderConfig();
    expect(none.startRung('fixer'), 1);
    expect(none.maxRung('fixer'), 5);
    const config = LadderConfig(
      rungs: [defs.Rung(1, 'sonnet', 'low'), defs.Rung(2, 'opus', 'high')],
      roles: {'test-writer': RoleRungs(start: 2), 'fixer': RoleRungs(max: 1)},
    );
    expect(config.startRung('test-writer'), 2);
    expect(config.maxRung('test-writer'), 2);
    expect(config.startRung('fixer'), 1);
    expect(config.maxRung('fixer'), 1);
    expect(config.startRung('implementer'), 1);
    expect(config.maxRung('implementer'), 2);
  });

  test('LadderConfig.load reads the worktree file through the shim (A11)', () {
    final dir = Directory.systemTemp.createTempSync('agentctl_ladder_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
    LadderConfig load() => ConfigRepository(ws.abs(_p)).ladder().orThrow();
    expect(load(), const LadderConfig());
    ws.write(
      _p,
      'ladder:\n'
      '  - {model: sonnet, effort: low}\n'
      '  - {model: opus, effort: high}\n'
      'roles:\n'
      '  test-writer: {start_rung: 2}\n',
    );
    final loaded = load();
    expect(_show(loaded.rungs), ['1 sonnet low', '2 opus high']);
    expect(loaded.roles, {'test-writer': const RoleRungs(start: 2)});
    expect(loaded.startRung('test-writer'), 2);
    expect(loaded.maxRung('test-writer'), 2);
  });

  test('the committed config.yaml climbs Haiku, Sonnet low to high, then Opus '
      'medium and high; lint-fixer and implementer start on Haiku, fixer and '
      'test-writer stop below Opus, and review fixes stop at Sonnet '
      'medium', () {
    final repo = ConfigRepository(File('config.yaml').absolute.path);
    final ladder = repo.ladder().orThrow();
    expect(_show(ladder.rungs), [
      '1 haiku medium',
      '2 sonnet low',
      '3 sonnet medium',
      '4 sonnet high',
      '5 opus medium',
      '6 opus high',
    ]);
    String bounds(String role) =>
        '${ladder.startRung(role)}-${ladder.maxRung(role)}';
    expect(bounds('lint-fixer'), '1-4');
    expect(bounds('implementer'), '1-6');
    expect(bounds('fixer'), '2-4');
    expect(bounds('test-writer'), '3-4');
    final review = ladder.rungs[repo.budgets().orThrow().reviewMaxRung - 1];
    expect('${review.model} ${review.effort}', 'sonnet medium');
  });
}
