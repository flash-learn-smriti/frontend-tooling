import 'dart:convert';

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
  final path = sqlite3mcDownload(ws.files, ws.root);
  bool holds(String root) => path == null
      ? _hasDownloads(ws.files, p.join(root, _shared))
      : ws.files.exists(p.join(root, path));
  if (holds(ws.root)) return;
  final source = (await mainCheckouts(
    ws,
    git,
  )).where(holds).map((root) => p.join(root, _shared)).firstOrNull;
  if (source == null) {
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

/// The root-relative path of the locked sqlite3mc download, or null when it
/// can't be determined.
String? sqlite3mcDownload(FileStore files, String root) {
  try {
    final Object? config = jsonDecode(
      files.read(p.join(root, '.dart_tool/package_config.json')).orThrow(),
    );
    if (config is! Map || config['packages'] is! List) return null;
    String? rootUri;
    for (final Object? pkg in config['packages'] as List<Object?>) {
      if (pkg is Map && pkg['name'] == 'sqlite3' && pkg['rootUri'] is String) {
        rootUri = pkg['rootUri'] as String;
        break;
      }
    }
    if (rootUri == null) return null;
    final String dir = Uri.parse(rootUri).toFilePath();
    final String hashes = files
        .read(p.join(dir, 'lib/src/hook/asset_hashes.dart'))
        .orThrow();
    final String? hash = RegExp(
      r"'libsqlite3mc\.x64\.linux\.so':\s*'([0-9a-f]{64})'",
    ).firstMatch(hashes)?.group(1);
    if (hash == null) return null;
    return '$_shared/sqlite3/build/download-${hash.substring(0, 8)}/libsqlite3mc.so';
  } on Object {
    return null;
  }
}

void _copy(FileStore files, String from, String to) {
  for (final e in files.list(from, recursive: true).orThrow()) {
    if (e.type == EntryType.file && p.basename(e.path) != '.lock') {
      files.copy(e.path, p.join(to, p.relative(e.path, from: from))).orThrow();
    }
  }
}
