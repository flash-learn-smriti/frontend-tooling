import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

const String _shared = '.dart_tool/hooks_runner/shared';

/// ponytail: Native-asset hooks (sqlite3's) download a prebuilt library on
/// first use, which neither sandbox allows, so a worktree copies the main
/// checkout's cache instead.
Future<void> seedNativeAssets(Workspace ws, GitRepositoryInterface git) async {
  if (!HostProfile.current.seedsNativeAssets) {
    return;
  }
  final String? path = sqlite3mcDownload(ws.files, ws.root);
  bool holds(String root) => path == null
      ? _hasDownloads(ws.files, p.posix.join(root, _shared))
      : ws.files.exists(p.posix.join(root, path));
  if (holds(ws.root)) {
    return;
  }
  final String? source = (await mainCheckouts(
    ws,
    git,
  )).where(holds).map((String root) => p.posix.join(root, _shared)).firstOrNull;
  if (source == null) {
    throw GateError(
      'no native-asset cache to seed the sandbox from. Run '
      '${HostProfile.current.nativeAssetsHint ?? 'a test that downloads them'} once in the main checkout '
      '(it downloads the native libraries), then re-run.',
    );
  }
  _copy(ws.files, source, ws.abs(_shared));
}

Future<List<String>> mainCheckouts(
  Workspace ws,
  GitRepositoryInterface git,
) async {
  final List<String> out = <String>[];
  final String? first = (await git.mainWorktree()).getOrElse((_) => null);
  if (first != null) {
    out.add(first);
  }
  final String common = (await git.commonDir()).getOrElse((_) => '');
  final String? worktree = (await git.configValue('core.worktree'))
      .getOrElse((_) => null);
  if (worktree != null && worktree.isNotEmpty) {
    out.add(
      p.posix.normalize(
        p.posix.isAbsolute(worktree)
            ? worktree
            : p.posix.join(ws.abs(common), worktree),
      ),
    );
  }
  return out;
}

bool _hasDownloads(FileStore files, String dir) {
  if (files.type(dir) != EntryType.directory) {
    return false;
  }
  return files
      .list(dir, recursive: true)
      .orThrow()
      .any(
        (FileEntry e) =>
            e.type == EntryType.directory &&
            p.basename(e.path).startsWith('download-'),
      );
}

String? sqlite3mcDownload(FileStore files, String root) {
  try {
    final Object? config = jsonDecode(
      files
          .read(p.posix.join(root, '.dart_tool/package_config.json'))
          .orThrow(),
    );
    if (config is! Map || config['packages'] is! List) {
      return null;
    }
    String? rootUri;
    for (final Object? pkg in config['packages'] as List<Object?>) {
      if (pkg is Map && pkg['name'] == 'sqlite3' && pkg['rootUri'] is String) {
        rootUri = pkg['rootUri'] as String;
        break;
      }
    }
    if (rootUri == null) {
      return null;
    }
    final String dir = Uri.parse(rootUri).toFilePath().replaceAll(r'\', '/');
    final String hashes = files
        .read(p.posix.join(dir, 'lib/src/hook/asset_hashes.dart'))
        .orThrow();
    final String? hash = RegExp(
      r"'libsqlite3mc\.x64\.linux\.so':\s*'([0-9a-f]{64})'",
    ).firstMatch(hashes)?.group(1);
    if (hash == null) {
      return null;
    }
    return '$_shared/sqlite3/build/download-${hash.substring(0, 8)}/libsqlite3mc.so';
  } on Object {
    return null;
  }
}

void _copy(FileStore files, String from, String to) {
  for (final FileEntry e in files.list(from, recursive: true).orThrow()) {
    if (e.type == EntryType.file && p.basename(e.path) != '.lock') {
      files
          .copy(
            e.path,
            p.posix.join(
              to,
              p.posix.joinAll(p.split(p.relative(e.path, from: from))),
            ),
          )
          .orThrow();
    }
  }
}
