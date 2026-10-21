import 'dart:io';

import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/config_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:test/test.dart';

const _path = '/cfg/config.yaml';

MemoryFileStore _store(String? text) => MemoryFileStore(files: {_path: ?text});

void _expectSame(ConfigRepositoryInterface a, ConfigRepositoryInterface b) {
  expect(a.board(), b.board());
  expect(a.budgets(), b.budgets());
  expect(a.ladder(), b.ladder());
  expect(a.forbidGlobal(), b.forbidGlobal());
}

void main() {
  test('at(path) reads the committed config.yaml to the same board, budgets, '
      'ladder and forbid_global as ConfigRepository (A10)', () {
    final store = _store(File('config.yaml').readAsStringSync());

    final repo = IoConfigFiles(store).at(_path);

    expect(repo.budgets().isRight(), isTrue);
    _expectSame(repo, ConfigRepository(_path, files: store));
  });

  test(
    "at(path) of a missing file gives ConfigRepository's defaults (A10)",
    () {
      final store = _store(null);

      _expectSame(
        IoConfigFiles(store).at(_path),
        ConfigRepository(_path, files: store),
      );
    },
  );

  test('at(path) of unparsable YAML gives the same parse Failure as '
      'ConfigRepository (A10)', () {
    final store = _store('budgets: [\n');

    final repo = IoConfigFiles(store).at(_path);

    expect(repo.budgets().isLeft(), isTrue);
    _expectSame(repo, ConfigRepository(_path, files: store));
  });

  test('at(path) reads through the injected FileStore, so two stores give '
      'two configs (A10)', () {
    final a = _store('budgets:\n  run_tokens: 111\n');
    final b = _store('budgets:\n  run_tokens: 222\n');

    final fromA = IoConfigFiles(a).at(_path).budgets();
    final fromB = IoConfigFiles(b).at(_path).budgets();

    expect(fromA.getOrElse((_) => throw StateError('left')).runTokens, 111);
    expect(fromB.getOrElse((_) => throw StateError('left')).runTokens, 222);
  });
}
