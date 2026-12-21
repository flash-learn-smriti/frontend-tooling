import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

const String _kPath = '/cfg/config.yaml';

MemoryFileStore _store(String? text) =>
    MemoryFileStore(files: <String, String>{_kPath: ?text});

void _expectSame(ConfigRepositoryInterface a, ConfigRepositoryInterface b) {
  // lint-allow: smriti/vacuous-asserts — A10 asserts two separately built adapters over one store give equal results; ConfigRepository is the reference
  expect(a.board(), b.board());
  // lint-allow: smriti/vacuous-asserts — A10 asserts two separately built adapters over one store give equal results; ConfigRepository is the reference
  expect(a.budgets(), b.budgets());
  // lint-allow: smriti/vacuous-asserts — A10 asserts two separately built adapters over one store give equal results; ConfigRepository is the reference
  expect(a.ladder(), b.ladder());
  // lint-allow: smriti/vacuous-asserts — A10 asserts two separately built adapters over one store give equal results; ConfigRepository is the reference
  expect(a.forbidGlobal(), b.forbidGlobal());
}

void main() {
  test(
    'at(path) matches ConfigRepository on the committed config.yaml (A10)',
    () {
      final MemoryFileStore store = _store(
        File('config.yaml').readAsStringSync(),
      );

      final ConfigRepositoryInterface repo = IoConfigFiles(store).at(_kPath);

      expect(
        repo.budgets().getOrElse((_) => throw StateError('left')).runTokens,
        1000000,
      );
      _expectSame(repo, ConfigRepository(_kPath, files: store));
    },
  );

  test(
    "at(path) of a missing file gives ConfigRepository's defaults (A10)",
    () {
      final MemoryFileStore store = _store(null);

      _expectSame(
        IoConfigFiles(store).at(_kPath),
        ConfigRepository(_kPath, files: store),
      );
    },
  );

  test('at(path) of unparsable YAML gives the same parse Failure as '
      'ConfigRepository (A10)', () {
    final MemoryFileStore store = _store('budgets: [\n');

    final ConfigRepositoryInterface repo = IoConfigFiles(store).at(_kPath);

    expect(
      repo.budgets(),
      const Left<Failure, Budgets>(
        Failure.parse('tool/agentctl/config.yaml', 'Expected node content.'),
      ),
    );
    _expectSame(repo, ConfigRepository(_kPath, files: store));
  });

  test('at(path) reads through the injected FileStore, so two stores give '
      'two configs (A10)', () {
    final MemoryFileStore a = _store('budgets:\n  run_tokens: 111\n');
    final MemoryFileStore b = _store('budgets:\n  run_tokens: 222\n');

    final Either<Failure, Budgets> fromA = IoConfigFiles(a)
        .at(_kPath)
        .budgets();
    final Either<Failure, Budgets> fromB = IoConfigFiles(b)
        .at(_kPath)
        .budgets();

    expect(fromA.getOrElse((_) => throw StateError('left')).runTokens, 111);
    expect(fromB.getOrElse((_) => throw StateError('left')).runTokens, 222);
  });
}
