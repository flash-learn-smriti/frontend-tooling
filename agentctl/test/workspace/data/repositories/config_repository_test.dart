import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/entities/forbid_rule.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/host_profiles.dart';
import '../../../support/mocks.dart';

const String _kPath = '/cfg/config.yaml';

ConfigRepository _repo(String text) => ConfigRepository(
  _kPath,
  files: MemoryFileStore(files: <String, String>{_kPath: text}),
);

void main() {
  test('with no file board is Right(null), budgets and ladder are defaults '
      'and forbidGlobal is empty (A11)', () {
    final ConfigRepository repo = ConfigRepository(
      _kPath,
      files: MemoryFileStore(),
    );

    expect(repo.board(), const Right<Failure, Object?>(null));
    expect(repo.budgets(), const Right<Failure, Budgets>(Budgets()));
    expect(repo.ladder(), const Right<Failure, LadderConfig>(LadderConfig()));
    expect(
      repo.forbidGlobal().getOrElse((_) => throw StateError('expected Right')),
      equals(<ForbidRule>[]),
    );
  });

  test("the committed config.yaml loads to today's board, budgets, ladder "
      'and forbid_global values (A11)', () {
    useProfile(
      const HostProfile(
        configOverrides: <String, Object?>{
          'board': <String, Object?>{
            'owner': 'flash-learn-smriti',
            'number': 1,
            'fields': <String, String>{
              'status': 'Status',
              'priority': 'Priority',
              'size': 'Size',
              'estimate': 'Estimate',
              'start': 'Start date',
              'target': 'Target date',
            },
            'statuses': <String, String>{
              'backlog': 'Backlog',
              'draft': 'Draft',
              'ready': 'Ready',
              'in_progress': 'In progress',
              'in_review': 'In review',
              'done': 'Done',
            },
          },
        },
      ),
    );
    final ConfigRepository repo = ConfigRepository(
      _kPath,
      files: MemoryFileStore(
        files: <String, String>{_kPath: File('config.yaml').readAsStringSync()},
      ),
    );

    final AgentctlConfig board = repo.board().getOrElse(
      (_) => throw StateError('left'),
    )!;
    expect(board.stepsPerDay, 10);
    expect(board.board.owner, 'flash-learn-smriti');
    expect(board.board.number, 1);
    expect(board.board.fields['start'], 'Start date');
    expect(board.board.statuses[BoardStatus.inProgress], 'In progress');

    final Budgets budgets = repo.budgets().getOrElse(
      (_) => throw StateError('left'),
    );
    expect(budgets.runTokens, 1000000);
    expect(budgets.phaseTokens, 1500000);
    expect(budgets.stepGateMinutes, 40);
    expect(budgets.systemPrompt, 'append');

    final LadderConfig ladder = repo.ladder().getOrElse(
      (_) => throw StateError('left'),
    );
    expect(ladder.rungs, hasLength(6));
    expect(ladder.rungs.first.model, 'haiku');
    expect(ladder.rungs.last.model, 'opus');
    expect(ladder.rungs.last.effort, 'high');
    expect(ladder.startRung('test-writer'), 1);
    expect(ladder.startRung('implementer'), 1);

    expect(
      repo.forbidGlobal().getOrElse((_) => throw StateError('left')),
      isEmpty,
    );
  });

  test('a file that is not valid YAML is Left(Failure.parse) naming '
      'tool/agentctl/config.yaml (A11)', () {
    _repo('a: [unclosed').budgets().fold((Failure f) {
      expect(
        f,
        isA<ParseFailure>().having(
          (ParseFailure p) => p.source,
          'source',
          'tool/agentctl/config.yaml',
        ),
      );
      expect(f.message, startsWith('tool/agentctl/config.yaml: '));
    }, (_) => fail('expected a Left'));
  });

  test("a bad budgets key is the parser's Failure, its message today's "
      'GateError text (A11)', () {
    final Either<Failure, Budgets> result = _repo(
      'budgets:\n  run_tokens: lots\n',
    ).budgets();

    expect(
      result.swap().getOrElse((_) => throw StateError('right')).message,
      'tool/agentctl/config.yaml: budgets.run_tokens must be a positive int',
    );
  });

  test('the file is read once per call through the given FileStore (A11)', () {
    final MockFileStore store = MockFileStore();
    when(() => store.exists(_kPath)).thenReturn(true);
    when(() => store.read(_kPath))
        .thenReturn(const Right<Failure, String>('budgets: {}\n'));
    final ConfigRepository repo = ConfigRepository(_kPath, files: store);

    expect(repo.budgets(), const Right<Failure, Budgets>(Budgets()));

    verify(() => store.read(_kPath)).called(1);
  });
}
