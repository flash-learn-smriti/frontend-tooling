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
    final ProcResult r = await ws.git(args);
    if (!r.ok) {
      return Left<Failure, String>(
        Failure.gate('git ${args.join(' ')} failed: ${r.stderr}'),
      );
    }
    return Right<Failure, String>(r.stdout.trim());
  }

  @override
  Future<Either<Failure, ProcResult>> run(
    List<String> args, {
    String? cwd,
  }) async => Right<Failure, ProcResult>(await ws.git(args, cwd: cwd));

  @override
  Future<Either<Failure, String>> topLevel() async {
    final ProcResult r = await ws.git(<String>['rev-parse', '--show-toplevel']);
    if (!r.ok) {
      return const Left<Failure, String>(
        Failure.gate('not inside a git repository'),
      );
    }
    return Right<Failure, String>(r.stdout.trim());
  }

  @override
  Future<Either<Failure, String?>> showFile(String rev, String path) async {
    final ProcResult r = await ws.git(<String>['show', '$rev:$path']);
    return Right<Failure, String?>(r.ok ? r.stdout : null);
  }

  @override
  Future<Either<Failure, String>> mergeBase(String a, String b) async {
    final ProcResult r = await ws.git(<String>['merge-base', a, b]);
    if (!r.ok) {
      return Left<Failure, String>(
        Failure.gate('${r.stdout}${r.stderr}'.trim()),
      );
    }
    return Right<Failure, String>(r.stdout.trim());
  }

  @override
  Future<Either<Failure, List<TrailerCommit>>> commitsOn(String rev) async {
    final ProcResult r = await ws.git(<String>[
      'log',
      '--format=%H%x1f%s%x1f%B%x1e',
      rev,
    ]);
    if (!r.ok) {
      return Left<Failure, List<TrailerCommit>>(
        Failure.gate('git log $rev failed: ${r.stderr}'),
      );
    }
    return Right<Failure, List<TrailerCommit>>(parseLog(r.stdout));
  }

  @override
  Future<Either<Failure, List<String>>> listFiles(List<String> paths) async {
    final ProcResult r = await ws.git(<String>[
      'ls-files',
      '-z',
      '--cached',
      '--others',
      '--exclude-standard',
      if (paths.isNotEmpty) ...<String>['--', ...paths],
    ]);
    if (!r.ok) {
      return Left<Failure, List<String>>(
        Failure.gate('git ls-files failed: ${r.stderr}'),
      );
    }
    return Right<Failure, List<String>>(
      r.stdout.split('\u0000').where((String e) => e.isNotEmpty).toList(),
    );
  }

  @override
  Future<Either<Failure, String?>> mainWorktree() async {
    final ProcResult r = await ws.git(<String>[
      'worktree',
      'list',
      '--porcelain',
    ]);
    for (final String line in r.stdout.split('\n')) {
      if (line.startsWith('worktree ')) {
        return Right<Failure, String?>(
          line.substring('worktree '.length).trim(),
        );
      }
    }
    return const Right<Failure, String?>(null);
  }

  @override
  Future<Either<Failure, String>> commonDir() async => Right<Failure, String>(
    (await ws.git(<String>['rev-parse', '--git-common-dir'])).stdout.trim(),
  );

  @override
  Future<Either<Failure, String?>> configValue(String key) async {
    final String value = (await ws.git(<String>['config', '--get', key])).stdout
        .trim();
    return Right<Failure, String?>(value.isEmpty ? null : value);
  }

  @override
  Future<Either<Failure, String>> branch() =>
      out(<String>['rev-parse', '--abbrev-ref', 'HEAD']);

  @override
  Future<Either<Failure, String>> head() => out(<String>['rev-parse', 'HEAD']);

  @override
  Future<Either<Failure, bool>> branchExists(String name) async =>
      Right<Failure, bool>(
        (await ws.git(<String>[
          'rev-parse',
          '--verify',
          '--quiet',
          'refs/heads/$name',
        ])).ok,
      );

  @override
  Future<Either<Failure, List<String>>> dirty() async {
    // ponytail: Git output is read NUL-separated because paths with spaces or
    // unicode would otherwise arrive quoted.
    final ProcResult r = await ws.git(<String>[
      'status',
      '--porcelain=v1',
      '-z',
      '-uall',
    ]);
    if (!r.ok) {
      return Left<Failure, List<String>>(
        Failure.gate('git status failed: ${r.stderr}'),
      );
    }
    final List<String> entries = r.stdout.split('\x00');
    final List<String> paths = <String>[];
    for (int i = 0; i < entries.length; i++) {
      final String e = entries[i];
      if (e.length < 4) {
        continue;
      }
      paths.add(e.substring(3));
      if (e[0] == 'R' || e[0] == 'C') {
        i++;
      }
    }
    return Right<Failure, List<String>>(
      paths.where((String path) => !isGateIgnored(path)).toList(),
    );
  }

  List<Change> _parseStatus(String text) {
    final List<String> parts = text.split('\x00');
    return <Change>[
      for (int i = 0; i + 1 < parts.length; i += 2)
        if (parts[i].isNotEmpty) Change(parts[i].substring(0, 1), parts[i + 1]),
    ];
  }

  @override
  Future<Either<Failure, List<Change>>> changesSince(String rev) async {
    final Either<Failure, String> diff = await out(<String>[
      'diff',
      '--no-renames',
      '--name-status',
      '-z',
      rev,
    ]);
    final Either<Failure, List<Change>> fresh = await untracked();
    return diff.flatMap(
      (String text) => fresh.map(
        (List<Change> files) => <Change>[
          ..._parseStatus(text),
          ...files,
        ].where((Change c) => !isGateIgnored(c.path)).toList(),
      ),
    );
  }

  @override
  Future<Either<Failure, List<Change>>> uncommitted() => changesSince('HEAD');

  @override
  Future<Either<Failure, List<Change>>> changesIn(String commit) async =>
      (await out(<String>[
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
  Future<Either<Failure, List<Change>>> trackedChanges() async =>
      (await out(<String>[
        'diff',
        '--no-renames',
        '--name-status',
        '-z',
        'HEAD',
      ])).map(
        (String t) =>
            _parseStatus(t)
                .where((Change c) => !isGateIgnored(c.path))
                .toList(),
      );

  @override
  Future<Either<Failure, List<Change>>> untracked() async =>
      (await out(<String>['ls-files', '--others', '--exclude-standard', '-z']))
          .map(
            (String text) => <Change>[
              for (final String path in text.split('\x00'))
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
        (dirs == null || dirs.any((String d) => path.startsWith('$d/'))) &&
        (where == null || where(path));

    // ponytail: Passes explicit diff prefixes because a caller's
    // diff.mnemonicprefix or diff.noprefix config would otherwise change what
    // `+++ ` lines look like.
    final Either<Failure, String> diff = await out(<String>[
      'diff',
      '--no-renames',
      '--src-prefix=a/',
      '--dst-prefix=b/',
      '-U0',
      rev,
    ]);
    final Either<Failure, List<Change>> fresh = await untracked();
    return diff.flatMap(
      (String text) => fresh.map((List<Change> files) {
        final List<String> lines = <String>[];
        bool skip = false;
        for (final String line in text.split('\n')) {
          if (line.startsWith('+++ ')) {
            final String path = line
                .substring(4)
                .replaceFirst(RegExp('^b/'), '');
            skip = isGenerated(path) || !inScope(path);
            continue;
          }
          if (skip || !line.startsWith('+') || line.startsWith('+++')) {
            continue;
          }
          lines.add(line.substring(1));
        }
        for (final Change change in files) {
          if (isGateIgnored(change.path) ||
              isGenerated(change.path) ||
              !inScope(change.path) ||
              !ws.exists(change.path)) {
            continue;
          }
          final String text = ws.read(change.path);
          lines.addAll(
            (text.endsWith('\n') ? text.substring(0, text.length - 1) : text)
                .split('\n'),
          );
        }
        return lines;
      }),
    );
  }

  List<String> _trailerArgs(Map<String, String> trailers) => <String>[
    '--extended-regexp',
    '--all-match',
    for (final MapEntry<String, String> e in trailers.entries)
      '--grep=^Agent-${e.key}: (${e.value})\$',
  ];

  @override
  Future<Either<Failure, String?>> findTrailerCommit(
    Map<String, String> trailers,
  ) async => (await out(<String>[
    'log',
    '-1',
    '--format=%H',
    ..._trailerArgs(trailers),
  ])).map((String sha) => sha.isEmpty ? null : sha);

  @override
  Future<Either<Failure, List<String>>> trailerCommits(
    Map<String, String> trailers,
  ) async =>
      (await out(<String>['log', '--format=%H', ..._trailerArgs(trailers)]))
          .map((String text) => text.isEmpty ? <String>[] : text.split('\n'));

  @override
  Future<Either<Failure, List<TrailerCommit>>> commitsSince(
    String base,
  ) async => (await out(<String>[
    'log',
    '--reverse',
    '--format=%H%x1f%s%x1f%B%x1f%cI%x1e',
    '$base..HEAD',
  ])).map(parseLog);

  @override
  Future<Either<Failure, bool>> remoteBranchExists(String branch) async =>
      Right<Failure, bool>(
        (await ws.git(<String>[
          'rev-parse',
          '--verify',
          '--quiet',
          'refs/remotes/origin/$branch',
        ])).ok,
      );

  @override
  Future<Either<Failure, bool>> isAncestor(String a, String b) async =>
      Right<Failure, bool>(
        (await ws.git(<String>['merge-base', '--is-ancestor', a, b])).ok,
      );

  @override
  Future<Either<Failure, MergeOutcome>> merge(
    String ref, {
    required String message,
  }) async {
    final ProcResult r = await ws.git(<String>[
      'merge',
      '--no-ff',
      '--no-edit',
      '-m',
      message,
      ref,
    ]);
    if (r.ok) {
      return Right<Failure, MergeOutcome>(
        r.stdout.contains('Already up to date')
            ? MergeOutcome.upToDate
            : MergeOutcome.merged,
      );
    }
    await ws.git(<String>['merge', '--abort']);
    return const Right<Failure, MergeOutcome>(MergeOutcome.conflict);
  }

  @override
  Future<Either<Failure, Unit>> fetch() => _fetch();

  @override
  Future<Either<Failure, Unit>> push(String branch, {bool force = false}) =>
      _push(branch, force: force);
}
