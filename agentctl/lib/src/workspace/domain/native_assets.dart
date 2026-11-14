import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:path/path.dart' as p;

import 'workspace.dart';

const _shared = '.dart_tool/hooks_runner/shared';

/// Native-asset build hooks (sqlite3's) download a prebuilt library on first
/// use, which neither sandbox allows. The download lands in a shared cache,
/// so a worktree gets it by copying the main checkout's cache: a plain file
/// copy, no network, no code run.
Future<void> seedNativeAssets(Workspace ws, GitRepositoryInterface git) async {
  if (_hasDownloads(ws.files, ws.abs(_shared))) return;
  final source = (await mainCheckouts(ws, git))
      .map((root) => p.join(root, _shared))
      .where((dir) => _hasDownloads(ws.files, dir))
      .firstOrNull;
  if (source == null || !_hasDownloads(ws.files, source)) {
    throw GateError(
      'no native-asset cache to seed the sandbox from. Run '
      '`cd packages/storage && flutter test test/src/database/sqlite3mc_test.dart` once in the main checkout '
      '(it downloads sqlite), then re-run.',
    );
  }
  _copy(ws.files, source, ws.abs(_shared));
}

/// Where the main checkout's working tree may be: the first `git worktree
/// list` entry, or — in a submodule, where that entry is the git dir — the
/// git dir's `core.worktree`.
Future<List<String>> mainCheckouts(
  Workspace ws,
  GitRepositoryInterface git,
) async {
  final out = <String>[];
  final first = (await git.mainWorktree()).getOrElse((_) => null);
  if (first != null) out.add(first);
  final common = (await git.commonDir()).getOrElse((_) => '');
  final worktree = (await git.configValue('core.worktree'))
      .getOrElse((_) => null);
  if (worktree != null && worktree.isNotEmpty) {
    out.add(
      p.normalize(
        p.isAbsolute(worktree) ? worktree : p.join(ws.abs(common), worktree),
      ),
    );
  }
  return out;
}

bool _hasDownloads(FileStore files, String dir) {
  if (files.type(dir) != EntryType.directory) return false;
  return files
      .list(dir, recursive: true)
      .orThrow()
      .any(
        (e) =>
            e.type == EntryType.directory &&
            p.basename(e.path).startsWith('download-'),
      );
}

void _copy(FileStore files, String from, String to) {
  for (final e in files.list(from, recursive: true).orThrow()) {
    if (e.type == EntryType.file && p.basename(e.path) != '.lock') {
      files.copy(e.path, p.join(to, p.relative(e.path, from: from))).orThrow();
    }
  }
}
