import 'dart:io';

import 'package:path/path.dart' as p;

import '../result.dart';
import '../workspace.dart';

const _shared = '.dart_tool/hooks_runner/shared';

/// Native-asset build hooks (sqlite3's) download a prebuilt library on first
/// use, which neither sandbox allows. The download lands in a shared cache,
/// so a worktree gets it by copying the main checkout's cache: a plain file
/// copy, no network, no code run.
Future<void> seedNativeAssets(Workspace ws) async {
  if (_hasDownloads(ws.abs(_shared))) return;
  final source = (await mainCheckouts(ws))
      .map((root) => p.join(root, _shared))
      .where(_hasDownloads)
      .firstOrNull;
  if (source == null || !_hasDownloads(source)) {
    throw GateError(
      'no native-asset cache to seed the sandbox from. Run '
      '`cd packages/flash_card && flutter test` once in the main checkout '
      '(it downloads sqlite), then re-run.',
    );
  }
  _copy(Directory(source), ws.abs(_shared));
}

/// Where the main checkout's working tree may be: the first `git worktree
/// list` entry, or — in a submodule, where that entry is the git dir — the
/// git dir's `core.worktree`.
Future<List<String>> mainCheckouts(Workspace ws) async {
  final out = <String>[];
  final list = await ws.run('git', ['worktree', 'list', '--porcelain']);
  final first = RegExp(
    r'^worktree (.+)$',
    multiLine: true,
  ).firstMatch(list.stdout)?[1];
  if (first != null) out.add(first);
  final common = (await ws.run('git', [
    'rev-parse',
    '--git-common-dir',
  ])).stdout.trim();
  final worktree = (await ws.run('git', [
    'config',
    '--get',
    'core.worktree',
  ])).stdout.trim();
  if (worktree.isNotEmpty) {
    out.add(
      p.normalize(
        p.isAbsolute(worktree) ? worktree : p.join(ws.abs(common), worktree),
      ),
    );
  }
  return out;
}

bool _hasDownloads(String dir) {
  final d = Directory(dir);
  if (!d.existsSync()) return false;
  return d
      .listSync(recursive: true)
      .any((e) => e is Directory && p.basename(e.path).startsWith('download-'));
}

void _copy(Directory from, String to) {
  for (final e in from.listSync(recursive: true)) {
    final rel = p.relative(e.path, from: from.path);
    if (e is File && p.basename(e.path) != '.lock') {
      e.copySync(
        (File(p.join(to, rel))..parent.createSync(recursive: true)).path,
      );
    }
  }
}
