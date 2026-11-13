import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

part 'git_repository_remote.dart';

@Injectable(as: GitRepositoryInterface)
class GitRepository implements GitRepositoryInterface {
  GitRepository(this.ws, this.retry);

  final Workspace ws;
  final InfraRetry retry;

  @override
  Future<Either<Failure, String>> out(List<String> args) async {
    final r = await ws.git(args);
    if (!r.ok) {
      return Left(Failure.gate('git ${args.join(' ')} failed: ${r.stderr}'));
    }
    return Right(r.stdout.trim());
  }

  @override
  Future<Either<Failure, ProcResult>> run(
    List<String> args, {
    String? cwd,
  }) async => Right(await ws.git(args, cwd: cwd));

  @override
  Future<Either<Failure, String>> topLevel() async {
    final r = await ws.git(['rev-parse', '--show-toplevel']);
    if (!r.ok) return Left(Failure.gate('not inside a git repository'));
    return Right(r.stdout.trim());
  }

  @override
  Future<Either<Failure, String?>> showFile(String rev, String path) async {
    final r = await ws.git(['show', '$rev:$path']);
    return Right(r.ok ? r.stdout : null);
  }

  @override
  Future<Either<Failure, String>> mergeBase(String a, String b) async {
    final r = await ws.git(['merge-base', a, b]);
    if (!r.ok) {
      return Left(Failure.gate('${r.stdout}${r.stderr}'.trim()));
    }
    return Right(r.stdout.trim());
  }

  @override
  Future<Either<Failure, List<TrailerCommit>>> commitsOn(String rev) async {
    final r = await ws.git(['log', '--format=%H%x1f%s%x1f%B%x1e', rev]);
    if (!r.ok) return Left(Failure.gate('git log $rev failed: ${r.stderr}'));
    return Right(parseLog(r.stdout));
  }

  @override
  Future<Either<Failure, List<String>>> listFiles(List<String> paths) async {
    final r = await ws.git([
      'ls-files',
      '-z',
      '--cached',
      '--others',
      '--exclude-standard',
      if (paths.isNotEmpty) ...['--', ...paths],
    ]);
    if (!r.ok) return Left(Failure.gate('git ls-files failed: ${r.stderr}'));
    return Right(r.stdout.split('\u0000').where((e) => e.isNotEmpty).toList());
  }

  @override
  Future<Either<Failure, String?>> mainWorktree() async {
    final r = await ws.git(['worktree', 'list', '--porcelain']);
    for (final line in r.stdout.split('\n')) {
      if (line.startsWith('worktree ')) {
        return Right(line.substring('worktree '.length).trim());
      }
    }
    return const Right(null);
  }

  @override
  Future<Either<Failure, String>> commonDir() async =>
      Right((await ws.git(['rev-parse', '--git-common-dir'])).stdout.trim());

  @override
  Future<Either<Failure, String?>> configValue(String key) async {
    final value = (await ws.git(['config', '--get', key])).stdout.trim();
    return Right(value.isEmpty ? null : value);
  }

  @override
  Future<Either<Failure, String>> branch() =>
      out(['rev-parse', '--abbrev-ref', 'HEAD']);

  @override
  Future<Either<Failure, String>> head() => out(['rev-parse', 'HEAD']);

  @override
  Future<Either<Failure, bool>> branchExists(String name) async => Right(
    (await ws.git(['rev-parse', '--verify', '--quiet', 'refs/heads/$name'])).ok,
  );

  @override
  Future<Either<Failure, List<String>>> dirty() async {
    // NUL-separated, so paths with spaces or unicode arrive unquoted.
    final r = await ws.git(['status', '--porcelain=v1', '-z', '-uall']);
    if (!r.ok) return Left(Failure.gate('git status failed: ${r.stderr}'));
    final entries = r.stdout.split('\x00');
    final paths = <String>[];
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      if (e.length < 4) continue;
      paths.add(e.substring(3));
      if (e[0] == 'R' || e[0] == 'C') i++; // the rename's source path follows
    }
    return Right(paths.where((path) => !isGateIgnored(path)).toList());
  }

  List<Change> _parseStatus(String text) {
    final parts = text.split('\x00');
    return [
      for (var i = 0; i + 1 < parts.length; i += 2)
        if (parts[i].isNotEmpty) Change(parts[i].substring(0, 1), parts[i + 1]),
    ];
  }

  @override
  Future<Either<Failure, List<Change>>> changesSince(String rev) async {
    final diff = await out([
      'diff',
      '--no-renames',
      '--name-status',
      '-z',
      rev,
    ]);
    final fresh = await untracked();
    return diff.flatMap(
      (text) => fresh.map(
        (files) => [
          ..._parseStatus(text),
          ...files,
        ].where((c) => !isGateIgnored(c.path)).toList(),
      ),
    );
  }

  @override
  Future<Either<Failure, List<Change>>> uncommitted() => changesSince('HEAD');

  @override
  Future<Either<Failure, List<Change>>> changesIn(String commit) async =>
      (await out([
        'diff-tree',
        '--root',
        '--no-commit-id',
        '--no-renames',
        '--name-status',
        '-r',
        '-z',
        commit,
      ])).map(_parseStatus);

  @override
  Future<Either<Failure, List<Change>>> trackedChanges() async => (await out([
    'diff',
    '--no-renames',
    '--name-status',
    '-z',
    'HEAD',
  ])).map((t) => _parseStatus(t).where((c) => !isGateIgnored(c.path)).toList());

  @override
  Future<Either<Failure, List<Change>>> untracked() async =>
      (await out(['ls-files', '--others', '--exclude-standard', '-z'])).map(
        (text) => [
          for (final path in text.split('\x00'))
            if (path.isNotEmpty) Change('A', path),
        ],
      );

  @override
  Future<Either<Failure, List<String>>> addedLines(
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
    final fresh = await untracked();
    return diff.flatMap(
      (text) => fresh.map((files) {
        final lines = <String>[];
        var skip = false;
        for (final line in text.split('\n')) {
          if (line.startsWith('+++ ')) {
            final path = line.substring(4).replaceFirst(RegExp('^b/'), '');
            skip = isGenerated(path) || !inScope(path);
            continue;
          }
          if (skip || !line.startsWith('+') || line.startsWith('+++')) continue;
          lines.add(line.substring(1));
        }
        for (final change in files) {
          if (isGateIgnored(change.path) ||
              isGenerated(change.path) ||
              !inScope(change.path) ||
              !ws.exists(change.path)) {
            continue;
          }
          final text = ws.read(change.path);
          lines.addAll(
            (text.endsWith('\n') ? text.substring(0, text.length - 1) : text)
                .split('\n'),
          );
        }
        return lines;
      }),
    );
  }

  List<String> _trailerArgs(Map<String, String> trailers) => [
    '--extended-regexp',
    '--all-match',
    for (final e in trailers.entries) '--grep=^Agent-${e.key}: (${e.value})\$',
  ];

  @override
  Future<Either<Failure, String?>> findTrailerCommit(
    Map<String, String> trailers,
  ) async =>
      (await out(['log', '-1', '--format=%H', ..._trailerArgs(trailers)]))
          .map((sha) => sha.isEmpty ? null : sha);

  @override
  Future<Either<Failure, List<String>>> trailerCommits(
    Map<String, String> trailers,
  ) async =>
      (await out(['log', '--format=%H', ..._trailerArgs(trailers)]))
          .map((text) => text.isEmpty ? <String>[] : text.split('\n'));

  @override
  Future<Either<Failure, List<TrailerCommit>>> commitsSince(
    String base,
  ) async => (await out([
    'log',
    '--reverse',
    '--format=%H%x1f%s%x1f%B%x1f%cI%x1e',
    '$base..HEAD',
  ])).map(parseLog);

  @override
  Future<Either<Failure, bool>> remoteBranchExists(String branch) async =>
      Right(
        (await ws.git([
          'rev-parse',
          '--verify',
          '--quiet',
          'refs/remotes/origin/$branch',
        ])).ok,
      );

  @override
  Future<Either<Failure, bool>> isAncestor(String a, String b) async =>
      Right((await ws.git(['merge-base', '--is-ancestor', a, b])).ok);

  @override
  Future<Either<Failure, MergeOutcome>> merge(
    String ref, {
    required String message,
  }) async {
    final r = await ws.git([
      'merge',
      '--no-ff',
      '--no-edit',
      '-m',
      message,
      ref,
    ]);
    if (r.ok) {
      return Right(
        r.stdout.contains('Already up to date')
            ? MergeOutcome.upToDate
            : MergeOutcome.merged,
      );
    }
    await ws.git(['merge', '--abort']);
    return const Right(MergeOutcome.conflict);
  }

  @override
  Future<Either<Failure, Unit>> fetch() => _fetch();

  @override
  Future<Either<Failure, Unit>> push(String branch, {bool force = false}) =>
      _push(branch, force: force);
}
