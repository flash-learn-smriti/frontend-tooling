import 'dart:convert';
import 'dart:math';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/remote_run.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

export 'package:agentctl/src/gates/domain/remote_run.dart' show RemoteRun;

class RemoteCheckout {
  RemoteCheckout(
    this.ws,
    this.host, {
    this.retryDelay = const Duration(seconds: 30),
  });

  final Workspace ws;
  final PlatformHost host;
  final Duration retryDelay;

  static final Random _random = Random.secure();

  static const String gateRef = 'refs/agentctl/gate';
  static const String _pidFile = '.dart_tool/agentctl-gate.pid';
  static const String _mkdirPwsh =
      'New-Item -ItemType Directory -Force -Path .dart_tool | Out-Null';
  static const String _mkdirZsh = 'mkdir -p .dart_tool';
  static const int _sshFailure = 255;
  static const Duration _probeTimeout = Duration(seconds: 60);
  static const Duration _gitTimeout = Duration(minutes: 5);
  static const Duration _pushTimeout = Duration(minutes: 10);
  static const Map<String, String> _identity = <String, String>{
    'GIT_AUTHOR_NAME': 'agentctl',
    'GIT_AUTHOR_EMAIL': 'agentctl@localhost',
    'GIT_COMMITTER_NAME': 'agentctl',
    'GIT_COMMITTER_EMAIL': 'agentctl@localhost',
  };
  static const List<String> _sshOptions = <String>[
    '-o',
    'BatchMode=yes',
    '-o',
    'ConnectTimeout=15',
  ];

  Future<RemoteRun> run(String command, {Duration? timeout}) async {
    if (!await _reachable()) {
      return const RemoteRun(reachable: false);
    }
    final String sha = await _snapshot();
    final ProcResult push = await _push(sha);
    if (!push.ok) {
      return RemoteRun(
        reachable: true,
        result: push,
        notes: <String>['pushing to ${host.name} failed: ${_detail(push)}'],
      );
    }
    final String? branch = await _branch();
    if (branch == null) {
      return RemoteRun(
        reachable: true,
        result: ProcResult(1, '', 'cannot read HEAD on ${host.name}'),
      );
    }
    if (branch.contains("'")) {
      final String note =
          'branch "$branch" on ${host.name} has a quote in its name; '
          'refusing to check out over it and ran nothing';
      return RemoteRun(
        reachable: true,
        result: ProcResult(1, '', note),
        notes: <String>[note],
      );
    }
    final ProcResult status = await _ssh('git status --porcelain');
    if (!status.ok) {
      return RemoteRun(
        reachable: true,
        result: status,
        notes: <String>[
          'git status --porcelain failed on ${host.name}: ${_detail(status)}',
        ],
      );
    }
    final List<String> notes = <String>[];
    _Stash? stash;
    if (status.stdout.trim().isNotEmpty) {
      stash = await _stash(notes);
      if (stash == null) {
        return RemoteRun(
          reachable: true,
          result: ProcResult(1, '', notes.join('; ')),
          notes: notes,
        );
      }
    }

    final ProcResult result;
    try {
      final ProcResult detach = await _ssh(
        'git checkout --force --detach $sha',
      );
      result = detach.ok ? await _mainCommand(command, timeout, notes) : detach;
    } finally {
      await _restore(branch, stash, notes);
    }
    if (result.timedOut) {
      notes.add(
        '"$command" timed out on ${host.name}; the remote job may still be running',
      );
    }
    return RemoteRun(reachable: true, result: result, notes: notes);
  }

  Future<ProcResult> _mainCommand(
    String command,
    Duration? timeout,
    List<String> notes,
  ) async {
    await _ssh(host.shell == RemoteShell.pwsh ? _mkdirPwsh : _mkdirZsh);
    final ProcResult r = await _ssh(
      _recordingPid(command),
      timeout: timeout,
      tty: host.shell == RemoteShell.zsh,
    );
    if (r.timedOut) {
      await _killTree(notes);
    }
    return r;
  }

  String _recordingPid(String command) => host.shell == RemoteShell.pwsh
      ? '\$PID | Set-Content $_pidFile; $command'
      : 'echo \$\$ > $_pidFile; $command';

  Future<void> _killTree(List<String> notes) async {
    try {
      final ProcResult read = await _ssh(
        host.shell == RemoteShell.pwsh
            ? 'Get-Content $_pidFile'
            : 'cat $_pidFile',
      );
      final int? pid = int.tryParse(read.stdout.trim());
      if (!read.ok || pid == null) {
        notes.add('no pid was recorded on ${host.name}; nothing was killed');
        return;
      }
      final ProcResult kill = await _ssh(
        host.shell == RemoteShell.pwsh
            ? 'taskkill /T /F /PID $pid'
            : 'pkill -TERM -P $pid; kill -TERM $pid',
      );
      if (!kill.ok) {
        notes.add('killing pid $pid on ${host.name} failed: ${_detail(kill)}');
      }
    } on Object catch (e) {
      notes.add('killing the timed out command on ${host.name} threw: $e');
    }
  }

  Future<bool> _reachable() async {
    if (await _probeOnce()) {
      return true;
    }
    await Future<void>.delayed(retryDelay);
    return _probeOnce();
  }

  Future<bool> _probeOnce() async {
    final ProcResult r = await ws.runWithEnv(
      'ssh',
      <String>[..._sshOptions, host.ssh, 'exit'],
      env: const <String, String>{},
      timeout: _probeTimeout,
    );
    return r.exitCode != _sshFailure && !r.timedOut;
  }

  Future<String> _snapshot() async {
    final String dir = ws.files.createTemp('agentctl-gate-index-').orThrow();
    final Map<String, String> env = <String, String>{
      'GIT_INDEX_FILE': p.join(dir, 'index'),
    };
    try {
      await _gitOk(<String>['add', '-A'], env: env);
      final String tree = (await _gitOk(<String>[
        'write-tree',
      ], env: env)).trim();
      return (await _gitOk(<String>[
        'commit-tree',
        tree,
        '-p',
        'HEAD',
        '-m',
        'gate',
      ], env: _identity)).trim();
    } finally {
      ws.files.delete(dir, recursive: true);
    }
  }

  Future<String> _gitOk(
    List<String> args, {
    Map<String, String> env = const <String, String>{},
  }) async {
    final ProcResult r = await ws.runWithEnv(
      'git',
      args,
      env: env,
      timeout: _gitTimeout,
    );
    if (!r.ok) {
      throw GateError('git ${args.first} failed: ${r.output.trim()}');
    }
    return r.stdout;
  }

  Future<ProcResult> _push(String sha) => ws.runWithEnv(
    'git',
    <String>['push', '--force', '${host.ssh}:${host.dir}', '$sha:$gateRef'],
    env: <String, String>{'GIT_SSH_COMMAND': 'ssh ${_sshOptions.join(' ')}'},
    timeout: _pushTimeout,
  );

  Future<String?> _branch() async {
    final ProcResult head = await _ssh('git symbolic-ref -q --short HEAD');
    if (head.ok && head.stdout.trim().isNotEmpty) {
      return head.stdout.trim();
    }
    final ProcResult sha = await _ssh('git rev-parse HEAD');
    final String text = sha.stdout.trim();
    return sha.ok && text.isNotEmpty ? text : null;
  }

  Future<_Stash?> _stash(List<String> notes) async {
    final String message =
        'agentctl-gate-${_random.nextInt(0x7fffffff).toRadixString(36)}'
        '${_random.nextInt(0x7fffffff).toRadixString(36)}';
    final ProcResult push = await _ssh('git stash push -u -m $message');
    if (!push.ok) {
      notes.add('stashing on ${host.name} failed: ${_detail(push)}');
      return null;
    }
    final String? ref = await _stashRef(message);
    if (ref == null) {
      notes.add(
        'stash "$message" is not listed on ${host.name}; '
        'left the changes there and ran nothing',
      );
      return null;
    }
    return _Stash(message, ref);
  }

  Future<String?> _stashRef(String message) async {
    final ProcResult list = await _ssh('git stash list');
    if (!list.ok) {
      return null;
    }
    for (final String line in const LineSplitter().convert(list.stdout)) {
      final RegExpMatch? m = _stashLine.firstMatch(line);
      if (m != null && line.trimRight().endsWith(' $message')) {
        return m.group(1);
      }
    }
    return null;
  }

  Future<void> _restore(
    String branch,
    _Stash? stash,
    List<String> notes,
  ) async {
    await _step(
      notes,
      'restoring $branch on ${host.name}',
      () => _ssh("git checkout --force '$branch'"),
    );
    if (stash != null) {
      await _step(
        notes,
        'stash pop of "${stash.message}" on ${host.name}',
        () => _ssh("git stash pop --index '${stash.ref}'"),
      );
    }
  }

  /// One restore step: a failure or a thrown error becomes a note, and the
  /// steps after it still run.
  Future<void> _step(
    List<String> notes,
    String label,
    Future<ProcResult> Function() step,
  ) async {
    try {
      final ProcResult r = await step();
      if (!r.ok) {
        notes.add('$label failed: ${_detail(r)}');
      }
    } on Object catch (e) {
      notes.add('$label threw: $e');
    }
  }

  Future<ProcResult> _ssh(
    String command, {
    Duration? timeout,
    bool tty = false,
  }) => ws.runWithEnv(
    'ssh',
    <String>[
      ..._sshOptions,
      if (tty) '-tt',
      host.ssh,
      remoteInvocation(host, command),
    ],
    env: const <String, String>{},
    timeout: timeout ?? _gitTimeout,
  );
}

class _Stash {
  const _Stash(this.message, this.ref);

  final String message;
  final String ref;
}

final RegExp _stashLine = RegExp(r'^(stash@\{\d+\}):');

/// The output of a failed step as a note: ssh banner lines (`** ...`) are
/// warnings about the connection, not the failure, so they are dropped.
String _detail(ProcResult r) => const LineSplitter()
    .convert(r.output)
    .where((String line) => !line.startsWith('** '))
    .join('\n')
    .trim();
