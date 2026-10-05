import 'dart_source.dart';
import 'result.dart';
import 'workspace.dart';

/// Paths ignored by every cleanliness check: gate reports and coverage output.
bool isGateIgnored(String path) =>
    path.startsWith('.agent/') || RegExp(r'(^|/)coverage/').hasMatch(path);

/// A working-tree change relative to some revision.
class Change {
  const Change(this.status, this.path);

  /// `A`, `M` or `D`.
  final String status;
  final String path;

  bool get isTest => path.contains('/test/');
  bool get isDart => path.endsWith('.dart');

  @override
  String toString() => '$status $path';
}

class Git {
  Git(this.ws);

  final Workspace ws;

  Future<String> out(List<String> args) async {
    final r = await ws.git(args);
    if (!r.ok) throw GateError('git ${args.join(' ')} failed: ${r.stderr}');
    return r.stdout.trim();
  }

  Future<String> branch() => out(['rev-parse', '--abbrev-ref', 'HEAD']);

  Future<String> head() => out(['rev-parse', 'HEAD']);

  /// Uncommitted paths (tracked and untracked), minus gate reports.
  Future<List<String>> dirty() async {
    // NUL-separated, so paths with spaces or unicode arrive unquoted.
    final r = await ws.git(['status', '--porcelain=v1', '-z', '-uall']);
    if (!r.ok) throw GateError('git status failed: ${r.stderr}');
    final entries = r.stdout.split('\x00');
    final paths = <String>[];
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      if (e.length < 4) continue;
      paths.add(e.substring(3));
      if (e[0] == 'R' || e[0] == 'C') i++; // the rename's source path follows
    }
    return paths.where((path) => !isGateIgnored(path)).toList();
  }

  Future<bool> branchExists(String name) async =>
      (await ws.git(['rev-parse', '--verify', '--quiet', 'refs/heads/$name']))
          .ok;

  /// Newest commit on HEAD carrying every `Agent-<key>: <value>` trailer in
  /// [trailers]; a value is an extended regex matched against the whole value.
  Future<String?> findTrailerCommit(Map<String, String> trailers) async {
    final sha = await out([
      'log',
      '-1',
      '--format=%H',
      '--extended-regexp',
      '--all-match',
      for (final e in trailers.entries)
        '--grep=^Agent-${e.key}: (${e.value})\$',
    ]);
    return sha.isEmpty ? null : sha;
  }

  /// Every commit on HEAD carrying all of [trailers] (see [findTrailerCommit]),
  /// newest first.
  Future<List<String>> trailerCommits(Map<String, String> trailers) async {
    final text = await out([
      'log',
      '--format=%H',
      '--extended-regexp',
      '--all-match',
      for (final e in trailers.entries)
        '--grep=^Agent-${e.key}: (${e.value})\$',
    ]);
    return text.isEmpty ? [] : text.split('\n');
  }

  /// Working tree (including untracked files) against [rev].
  Future<List<Change>> changesSince(String rev) async {
    final parts = (await out([
      'diff',
      '--no-renames',
      '--name-status',
      '-z',
      rev,
    ])).split('\x00');
    final changes = <Change>[
      for (var i = 0; i + 1 < parts.length; i += 2)
        if (parts[i].isNotEmpty) Change(parts[i].substring(0, 1), parts[i + 1]),
    ];
    changes.addAll(await untracked());
    return changes.where((c) => !isGateIgnored(c.path)).toList();
  }

  /// Uncommitted changes against HEAD.
  Future<List<Change>> uncommitted() => changesSince('HEAD');

  /// Paths [commit] changed against its first parent; none for a merge.
  Future<List<Change>> changesIn(String commit) async {
    final parts = (await out([
      'diff-tree',
      '--root',
      '--no-commit-id',
      '--no-renames',
      '--name-status',
      '-r',
      '-z',
      commit,
    ])).split('\x00');
    return [
      for (var i = 0; i + 1 < parts.length; i += 2)
        if (parts[i].isNotEmpty) Change(parts[i].substring(0, 1), parts[i + 1]),
    ];
  }

  /// Tracked changes against HEAD, without untracked files.
  Future<List<Change>> trackedChanges() async {
    final parts = (await out([
      'diff',
      '--no-renames',
      '--name-status',
      '-z',
      'HEAD',
    ])).split('\x00');
    return [
      for (var i = 0; i + 1 < parts.length; i += 2)
        if (parts[i].isNotEmpty) Change(parts[i].substring(0, 1), parts[i + 1]),
    ].where((c) => !isGateIgnored(c.path)).toList();
  }

  /// Files git doesn't know and doesn't ignore.
  Future<List<Change>> untracked() async {
    final text = await out([
      'ls-files',
      '--others',
      '--exclude-standard',
      '-z',
    ]);
    return [
      for (final path in text.split('\x00'))
        if (path.isNotEmpty) Change('A', path),
    ];
  }

  /// Lines added in the working tree since [rev], untracked files included.
  /// Generated files are skipped: their boilerplate isn't a human's doing.
  /// With [dirs], only files under one of those directories count — callers
  /// scope this to a step's own packages so unrelated commits on the branch
  /// (other steps, other tooling) can't trip a step's gate. With [where], only
  /// files it accepts count too.
  Future<List<String>> addedLines(
    String rev, {
    List<String>? dirs,
    bool Function(String path)? where,
  }) async {
    bool inScope(String path) =>
        (dirs == null || dirs.any((d) => path.startsWith('$d/'))) &&
        (where == null || where(path));

    // Explicit prefixes: a caller's diff.mnemonicprefix/diff.noprefix config
    // would otherwise change what `+++ ` lines look like.
    final diff = await out([
      'diff',
      '--no-renames',
      '--src-prefix=a/',
      '--dst-prefix=b/',
      '-U0',
      rev,
    ]);
    final lines = <String>[];
    var skip = false;
    for (final line in diff.split('\n')) {
      if (line.startsWith('+++ ')) {
        final path = line.substring(4).replaceFirst(RegExp('^b/'), '');
        skip = isGenerated(path) || !inScope(path);
        continue;
      }
      if (skip || !line.startsWith('+') || line.startsWith('+++')) continue;
      lines.add(line.substring(1));
    }
    for (final change in await untracked()) {
      if (isGateIgnored(change.path) ||
          isGenerated(change.path) ||
          !inScope(change.path) ||
          !ws.exists(change.path)) {
        continue;
      }
      lines.addAll(ws.read(change.path).split('\n'));
    }
    return lines;
  }
}
