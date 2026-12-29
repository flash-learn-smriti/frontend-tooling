import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/core/dart_source.dart' show isGenerated;
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/secrets.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart'
    show isProtectedPath, protectedPaths;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

export 'entities/git_entities.dart' show MergeOutcome;

part 'repo_halt.dart';
part 'repo_scope.dart';
part 'repo_commit.dart';
part 'repo_secret_scan.dart';

// quality-ignore: dependency-fan-out — Repo is the facade the commands call, and its collaborators are the workspace, git port, templates, secrets loader and ledger hooks.

bool neverStaged(String path) =>
    path.startsWith('.agent/') ||
    RegExp(r'(^|/)env/\.env\.[a-z]+$').hasMatch(path) ||
    RegExp('(^|/)tls/').hasMatch(path) ||
    RegExp('(^|/)coverage/').hasMatch(path);

String? gitDirOf(String root, {required FileStore files}) {
  final String dotGit = p.join(root, '.git');
  final String dir;
  switch (files.type(dotGit, followLinks: false)) {
    case EntryType.directory:
      dir = dotGit;
    case EntryType.file:
      final RegExpMatch? m = RegExp(
        r'^gitdir:\s*(.+?)\s*$',
        multiLine: true,
      ).firstMatch(files.read(dotGit).orThrow());
      if (m == null) {
        return null;
      }
      dir = p.normalize(p.join(root, m[1]));
    case EntryType.link:
    case EntryType.notFound:
      return null;
  }
  return files.exists(dir) ? files.resolveLinks(dir).orThrow() : null;
}

class Repo {
  Repo(
    this.ws, {
    required GitRepositoryInterface git,
    required this.environment,
    this.secrets,
    this.log,
    this.record,
    String Function(String rel)? read,
  }) : gitRepository = git,
       templates = Templates(ws, read: read);

  final Workspace ws;
  final GitRepositoryInterface gitRepository;
  final Templates templates;
  final void Function(String line)? log;
  final void Function(LedgerRow row)? record;
  final Map<String, String> environment;

  SecretSet? secrets;

  Future<void> fetch() => gitRepository.fetch().orThrow();

  Future<bool> remoteBranchExists(String branch) =>
      gitRepository.remoteBranchExists(branch).orThrow();

  Future<bool> isAncestor(String a, String b) =>
      gitRepository.isAncestor(a, b).orThrow();

  Future<List<TrailerCommit>> commitsSince(String base) =>
      gitRepository.commitsSince(base).orThrow();

  Future<MergeOutcome> merge(String ref, {required String message}) =>
      gitRepository.merge(ref, message: message).orThrow();

  Future<List<String>> protectedChanges({bool selfHosting = false}) async {
    final ProcResult r = await ws.git(<String>[
      'status',
      '--porcelain=v1',
      '-z',
      '-uall',
      '--',
      ...protectedPaths,
    ]);
    if (!r.ok) {
      throw GateError('git status failed: ${r.stderr}');
    }
    final List<String> changed = _protectedEntries(
      r.stdout.split('\x00'),
      selfHosting: selfHosting,
    );
    if (ws.gitDir != null && gitDirOf(ws.root, files: ws.files) != ws.gitDir) {
      changed.add('.git');
    }
    return changed;
  }

  static List<String> _protectedEntries(
    List<String> entries, {
    required bool selfHosting,
  }) {
    final List<String> changed = <String>[];
    for (int i = 0; i < entries.length; i++) {
      final String e = entries[i];
      if (e.length < 4) {
        continue;
      }
      final bool moved = e[0] == 'R' || e[0] == 'C';
      final String? from = moved && i + 1 < entries.length
          ? entries[i + 1]
          : null;
      if (moved) {
        i++;
      }
      if (_touchesProtected(e.substring(3), from, selfHosting: selfHosting)) {
        changed.add(e.trim());
      }
    }
    return changed;
  }

  static bool _touchesProtected(
    String path,
    String? from, {
    required bool selfHosting,
  }) =>
      isProtectedPath(path, selfHosting: selfHosting) ||
      (from != null && isProtectedPath(from, selfHosting: selfHosting));

  Future<List<Change>> pending() async => <Change>[
    for (final Change c in await gitRepository.uncommitted().orThrow())
      if (!neverStaged(c.path)) c,
  ];

  Future<String> commit({
    required String subject,
    required Map<String, String> trailers,
    required CommitScope scope,
    String body = '',
  }) async {
    final List<Change> all = await pending();
    return RepoCommit(
      ws,
      git: gitRepository,
      templates: templates,
      secrets: RepoSecretScan(
        ws,
        gitRepository,
        () =>
            secrets = (secrets ?? SecretSet.load(ws, environment: environment))
                .refreshed(),
      ),
      log: log,
      record: record,
    ).commit(
      pending: all,
      subject: subject,
      trailers: trailers,
      scope: scope,
      body: body,
    );
  }

  Future<void> push(String branch, {bool force = false}) =>
      gitRepository.push(branch, force: force).orThrow();
}
