import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/gates/data/remote_checkout.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/platforms_fixture.dart';
import '../../support/recording_shell.dart';

const String _dir = 'Projects/smriti-mono/frontend';

const PlatformHost _win = PlatformHost(
  name: 'win',
  ssh: 'win',
  shell: RemoteShell.pwsh,
  dir: _dir,
);

const PlatformHost _mac = PlatformHost(
  name: 'mac',
  ssh: 'mac',
  shell: RemoteShell.zsh,
  dir: _dir,
);

const ProcResult _ok = ProcResult(0, '', '');

final RegExp _encodedTail = RegExp(r'-EncodedCommand (\S+)$');

final RegExp _zshWrapper = RegExp(r"^zsh -lic '(.*)'$", dotAll: true);

final RegExp _pushedStash = RegExp(r"stash push -u -m (agentctl-gate-[^\s']+)");

/// Decodes the UTF-16LE base64 of a pwsh `-EncodedCommand`.
String _decodeUtf16Le(String base64Text) {
  final List<int> bytes = base64Decode(base64Text);
  final List<int> units = <int>[
    for (int i = 0; i + 1 < bytes.length; i += 2)
      bytes[i] | (bytes[i + 1] << 8),
  ];
  return String.fromCharCodes(units);
}

/// An ssh argument, with a pwsh encoded command shown as the command it holds
/// and a zsh script's quote escaping undone.
String _plain(Object? arg) {
  final String text = '$arg';
  final RegExpMatch? m = _encodedTail.firstMatch(text);
  return m == null
      ? text.replaceAll(r"'\''", "'")
      : _decodeUtf16Le(m.group(1)!);
}

/// The command a zsh invocation runs, with the outer quoting undone.
String _zshScript(String text) {
  final RegExpMatch? m = _zshWrapper.firstMatch(text);
  return m == null ? text : m.group(1)!.replaceAll(r"'\''", "'");
}

/// The command each ssh call runs on its host, for pwsh and zsh invocations.
List<String> _remoteCommands(RecordingShell s) => <String>[
  for (final (String, List<dynamic>) c in s.calls)
    if (c.$1 == 'ssh') _zshScript(remoteCommandText(c.$2.last)),
];

bool _hasCommand(List<String> commands, String needle) =>
    commands.any((String c) => c.contains(needle));

String _line(String exe, List<dynamic> args) =>
    '$exe ${args.map(_plain).join(' ')}';

List<String> _lines(RecordingShell s) => <String>[
  for (final (String, List<dynamic>) c in s.calls) _line(c.$1, c.$2),
];

int _indexOf(RecordingShell s, String needle, {int from = 0}) {
  final List<String> lines = _lines(s);
  return lines.indexWhere((String l) => l.contains(needle), from);
}

void _inOrder(RecordingShell s, List<String> needles) {
  final List<String> lines = _lines(s);
  int at = -1;
  for (final String n in needles) {
    final int i = lines.indexWhere((String l) => l.contains(n), at + 1);
    expect(
      i,
      greaterThan(at),
      reason: 'no "$n" after call $at in:\n${lines.join('\n')}',
    );
    at = i;
  }
}

/// The message of the stash this run pushed, or '' when none was pushed.
String _pushedMessage(RecordingShell s) {
  for (final String l in _lines(s)) {
    final RegExpMatch? m = _pushedStash.firstMatch(l);
    if (m != null) {
      return m.group(1)!;
    }
  }
  return '';
}

String _stashListing(RecordingShell s) {
  final String msg = _pushedMessage(s);
  return msg.isEmpty ? '' : 'stash@{0}: On main: $msg\n';
}

bool _isSsh(String e, List<String> a) => e == 'ssh';

bool _sshHas(String e, List<String> a, String needle) =>
    _isSsh(e, a) && _line(e, a).contains(needle);

bool _isProbe(String e, List<String> a) => _isSsh(e, a) && a.last == 'exit';

void _stubSnapshot(RecordingShell s) {
  s
    ..on(
      (String e, List<String> a) =>
          e == 'git' && _line(e, a).contains('add -A'),
      _ok,
    )
    ..on(
      (String e, List<String> a) =>
          e == 'git' && _line(e, a).contains('write-tree'),
      const ProcResult(0, 'treesha\n', ''),
    )
    ..on(
      (String e, List<String> a) =>
          e == 'git' && _line(e, a).contains('commit-tree'),
      const ProcResult(0, 'snapsha\n', ''),
    );
}

void _stubRemote(RecordingShell s, {bool dirty = false}) {
  s
    ..on(_isProbe, _ok)
    ..on(
      (String e, List<String> a) => _sshHas(e, a, 'symbolic-ref'),
      const ProcResult(0, 'main\n', ''),
    )
    ..on(
      (String e, List<String> a) => _sshHas(e, a, 'status --porcelain'),
      ProcResult(0, dirty ? ' M lib/a.dart\n' : '', ''),
    )
    ..on((String e, List<String> a) => _sshHas(e, a, 'stash push'), _ok)
    ..onCall(
      (String e, List<String> a) => _sshHas(e, a, 'stash list'),
      (_) => ProcResult(0, _stashListing(s), ''),
    );
}

RecordingShell _shell({bool dirty = false}) {
  final RecordingShell s = RecordingShell();
  _stubSnapshot(s);
  _stubRemote(s, dirty: dirty);
  return s;
}

RemoteCheckout _checkout(RecordingShell s, [PlatformHost host = _win]) {
  final Directory root = Directory.systemTemp.createTempSync('remote_co_');
  addTearDown(() => root.deleteSync(recursive: true));
  final Workspace ws = Workspace(root.path, s, files: const IoFileStore());
  return RemoteCheckout(ws, host, retryDelay: Duration.zero);
}

/// The main command as the host runs it: prefixed with the line that records
/// the remote shell's pid in the checkout, for the timeout kill.
String _wrapped(PlatformHost host, String run) => host.shell == RemoteShell.pwsh
    ? r'$PID | Set-Content .dart_tool/agentctl-gate.pid; ' + run
    : r'echo $$ > .dart_tool/agentctl-gate.pid; ' + run;

String _invocation(String run) => remoteInvocation(_win, _wrapped(_win, run));

bool _isKill(String e, List<dynamic> a) {
  final List<String> args = <String>[for (final Object? x in a) '$x'];
  return _sshHas(e, args, 'taskkill') || _sshHas(e, args, 'pkill');
}

bool _isPidRead(String e, List<String> a) =>
    _sshHas(e, a, 'agentctl-gate.pid') && !_sshHas(e, a, 'just test');

void main() {
  test(
    'snapshots the worktree into a temporary index, never the repo index',
    () async {
      final RecordingShell s = _shell();
      await _checkout(s).run('just test');

      final int add = _indexOf(s, 'add -A');
      final int write = _indexOf(s, 'write-tree');
      expect(add, isNonNegative);
      expect(write, greaterThan(add));
      final String index = s.envs[add]['GIT_INDEX_FILE'] ?? '';
      expect(index, isNotEmpty);
      expect(index, isNot(endsWith('.git/index')));
      expect(s.envs[write]['GIT_INDEX_FILE'], index);
    },
  );

  test(
    'commits the snapshot on HEAD and pushes only the gate ref to the host',
    () async {
      final RecordingShell s = _shell();
      await _checkout(s).run('just test');

      expect(
        _lines(
          s,
        ).any((String l) => l.endsWith('commit-tree treesha -p HEAD -m gate')),
        isTrue,
      );
      _inOrder(s, <String>[
        'write-tree',
        'commit-tree treesha',
        'push --force win:$_dir snapsha:refs/agentctl/gate',
      ]);
    },
  );

  test('commit-tree carries a git identity in its environment', () async {
    final RecordingShell s = _shell();
    await _checkout(s).run('just test');

    final int i = _indexOf(s, 'commit-tree');
    expect(i, isNonNegative);
    expect(s.envs[i], containsPair('GIT_AUTHOR_NAME', 'agentctl'));
    expect(s.envs[i], containsPair('GIT_AUTHOR_EMAIL', 'agentctl@localhost'));
    expect(s.envs[i], containsPair('GIT_COMMITTER_NAME', 'agentctl'));
    expect(
      s.envs[i],
      containsPair('GIT_COMMITTER_EMAIL', 'agentctl@localhost'),
    );
  });

  test(
    'the reachability probe runs first, before any snapshot or push',
    () async {
      final RecordingShell s = _shell();
      await _checkout(s).run('just test');

      expect(
        _lines(s).first,
        'ssh -o BatchMode=yes -o ConnectTimeout=15 win exit',
      );
      _inOrder(s, <String>['win exit', 'add -A', 'push --force']);
    },
  );

  test('a clean remote is detached at the snapshot, runs the command and is '
      'restored to its branch, with no stash', () async {
    final RecordingShell s = _shell();
    final RemoteRun run = await _checkout(s).run('just test');

    _inOrder(s, <String>[
      'push --force',
      'symbolic-ref',
      'status --porcelain',
      'checkout --force --detach snapsha',
      'just test',
      "checkout --force 'main'",
    ]);
    expect(_lines(s).where((String l) => l.contains('stash')), isEmpty);
    expect(run.reachable, isTrue);
    expect(run.result?.ok, isTrue);
  });

  test(
    'a dirty remote stashes its changes under a unique message before '
    'detaching and pops that stash by ref after restoring the branch',
    () async {
      final RecordingShell s = _shell(dirty: true);
      await _checkout(s).run('just test');

      final String msg = _pushedMessage(s);
      expect(msg, startsWith('agentctl-gate-'));
      _inOrder(s, <String>[
        'status --porcelain',
        'stash push -u -m $msg',
        'stash list',
        'checkout --force --detach snapsha',
        'just test',
        "checkout --force 'main'",
        "stash pop --index 'stash@{0}'",
      ]);
    },
  );

  test('the stash is popped by the ref that lists its message, not by the '
      'position it was pushed to', () async {
    final RecordingShell s = _shell(dirty: true);
    s.onCall(
      (String e, List<String> a) => _sshHas(e, a, 'stash list'),
      (_) => ProcResult(
        0,
        'stash@{0}: On main: someone-elses-work\n'
            'stash@{1}: On main: ${_pushedMessage(s)}\n',
        '',
      ),
    );
    await _checkout(s).run('just test');

    _inOrder(s, <String>[
      "checkout --force 'main'",
      "stash pop --index 'stash@{1}'",
    ]);
    expect(_lines(s).any((String l) => l.contains('stash@{0}')), isFalse);
  });

  test('a stash push that succeeds but is not listed under its message is not '
      'popped, and the detach does not run over the unsaved changes', () async {
    final RecordingShell s = _shell(dirty: true)
      ..onCall(
        (String e, List<String> a) => _sshHas(e, a, 'stash list'),
        (_) =>
            const ProcResult(0, 'stash@{0}: On main: someone-elses-work\n', ''),
      );
    final RemoteRun run = await _checkout(s).run('just test');

    expect(run.result?.ok, isFalse);
    expect(run.notes, isNotEmpty);
    expect(_lines(s).any((String l) => l.contains('stash pop')), isFalse);
    expect(
      _lines(s).any((String l) => l.contains('checkout --force --detach')),
      isFalse,
    );
    expect(_lines(s).any((String l) => l.contains('just test')), isFalse);
  });

  test('the command goes over ssh through the host invocation, with the given '
      'timeout', () async {
    final RecordingShell s = _shell();
    await _checkout(s).run('just test', timeout: const Duration(minutes: 5));

    final int i = s.calls.indexWhere(
      ((String, List<dynamic>) c) =>
          c.$1 == 'ssh' && c.$2.last == _invocation('just test'),
    );
    expect(i, isNonNegative);
    expect(s.calls[i].$2, <String>[
      '-o',
      'BatchMode=yes',
      '-o',
      'ConnectTimeout=15',
      'win',
      _invocation('just test'),
    ]);
    expect(s.timeouts[i], const Duration(minutes: 5));
  });

  test('a zsh host runs the main command under ssh -tt, while the probe and '
      'restore do not', () async {
    final RecordingShell s = _shell();
    await _checkout(s, _mac).run('just test');

    final String command = remoteInvocation(_mac, _wrapped(_mac, 'just test'));
    final int i = s.calls.indexWhere(
      ((String, List<dynamic>) c) => c.$1 == 'ssh' && c.$2.last == command,
    );
    expect(i, isNonNegative);
    expect(s.calls[i].$2, contains('-tt'));
    for (int j = 0; j < s.calls.length; j++) {
      if (j == i || s.calls[j].$1 != 'ssh') {
        continue;
      }
      expect(
        s.calls[j].$2,
        isNot(contains('-tt')),
        reason: 'ssh call $j: ${_line('ssh', s.calls[j].$2)}',
      );
    }
  });

  test('a pwsh host never runs anything under ssh -tt', () async {
    final RecordingShell s = _shell(dirty: true);
    await _checkout(s).run('just test');

    expect(
      s.calls.where(((String, List<dynamic>) c) => c.$2.contains('-tt')),
      isEmpty,
    );
  });

  test('the branch is restored even when the command fails', () async {
    final RecordingShell s = _shell(dirty: true)
      ..on(
        (String e, List<String> a) => _sshHas(e, a, 'just test'),
        const ProcResult(1, 'boom', ''),
      );
    final RemoteRun run = await _checkout(s).run('just test');

    expect(run.result?.exitCode, 1);
    _inOrder(s, <String>[
      'just test',
      "checkout --force 'main'",
      'stash pop --index',
    ]);
  });

  test(
    'a command that times out notes that the remote job may still be running, '
    'and the restore still runs',
    () async {
      final RecordingShell s = _shell(dirty: true)
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'just test'),
          const ProcResult(ProcResult.timedOutCode, '', ''),
        );
      final RemoteRun run = await _checkout(s).run('just test');

      expect(run.result?.timedOut, isTrue);
      expect(
        run.notes.any(
          (String n) =>
              RegExp('still be running', caseSensitive: false).hasMatch(n),
        ),
        isTrue,
      );
      _inOrder(s, <String>[
        'just test',
        "checkout --force 'main'",
        'stash pop --index',
      ]);
    },
  );

  test(
    'a failed restore goes into the notes and does not flip the result',
    () async {
      final RecordingShell s = _shell()
        ..on(
          (String e, List<String> a) =>
              _sshHas(e, a, "checkout --force 'main'"),
          const ProcResult(1, '', 'cannot restore'),
        );
      final RemoteRun run = await _checkout(s).run('just test');

      expect(run.result?.ok, isTrue);
      expect(run.notes, isNotEmpty);
    },
  );

  test('a failed branch restore does not stop the stash pop', () async {
    final RecordingShell s = _shell(dirty: true)
      ..on(
        (String e, List<String> a) => _sshHas(e, a, "checkout --force 'main'"),
        const ProcResult(1, '', 'cannot restore'),
      );
    final RemoteRun run = await _checkout(s).run('just test');

    _inOrder(s, <String>[
      "checkout --force 'main'",
      "stash pop --index 'stash@{0}'",
    ]);
    expect(run.notes, isNotEmpty);
  });

  test(
    'a restore step that throws does not stop the stash pop or escape run()',
    () async {
      final RecordingShell s = _shell(dirty: true)
        ..onCall(
          (String e, List<String> a) =>
              _sshHas(e, a, "checkout --force 'main'"),
          (_) => throw StateError('ssh dropped'),
        );
      final RemoteRun run = await _checkout(s).run('just test');

      _inOrder(s, <String>[
        "checkout --force 'main'",
        "stash pop --index 'stash@{0}'",
      ]);
      expect(run.notes, isNotEmpty);
    },
  );

  test(
    'a failed stash pop leaves a note that names the stash message',
    () async {
      final RecordingShell s = _shell(dirty: true)
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'stash pop'),
          const ProcResult(1, '', 'conflict in lib/a.dart'),
        );
      final RemoteRun run = await _checkout(s).run('just test');

      final String msg = _pushedMessage(s);
      expect(msg, startsWith('agentctl-gate-'));
      expect(run.result?.ok, isTrue);
      expect(run.notes.any((String n) => n.contains(msg)), isTrue);
    },
  );

  test(
    'a detached remote HEAD is recorded by its sha and restored to it',
    () async {
      final RecordingShell s = _shell()
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'symbolic-ref'),
          const ProcResult(1, '', ''),
        )
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'rev-parse HEAD'),
          const ProcResult(0, 'headsha\n', ''),
        );
      await _checkout(s).run('just test');

      _inOrder(s, <String>[
        'checkout --force --detach snapsha',
        'just test',
        "checkout --force 'headsha'",
      ]);
      expect(
        _lines(s).any((String l) => l.contains("checkout --force 'main'")),
        isFalse,
      );
    },
  );

  test('an unreadable HEAD aborts before the checkout is touched', () async {
    final RecordingShell s = _shell(dirty: true)
      ..on(
        (String e, List<String> a) => _sshHas(e, a, 'symbolic-ref'),
        const ProcResult(1, '', 'fatal'),
      )
      ..on(
        (String e, List<String> a) => _sshHas(e, a, 'rev-parse HEAD'),
        const ProcResult(1, '', 'fatal'),
      );
    final RemoteRun run = await _checkout(s).run('just test');

    expect(run.reachable, isTrue);
    expect(run.result?.ok, isFalse);
    expect(_lines(s).any((String l) => l.contains('stash')), isFalse);
    expect(_lines(s).any((String l) => l.contains('checkout')), isFalse);
    expect(_lines(s).any((String l) => l.contains('just test')), isFalse);
  });

  test('a failing git status aborts before any stash or checkout, with a note '
      'that mentions status', () async {
    final RecordingShell s = _shell()
      ..on(
        (String e, List<String> a) => _sshHas(e, a, 'status --porcelain'),
        const ProcResult(128, '', 'fatal: index file corrupt'),
      );
    final RemoteRun run = await _checkout(s).run('just test');

    expect(run.reachable, isTrue);
    expect(run.result?.ok, isFalse);
    expect(
      run.notes.any((String n) => n.toLowerCase().contains('status')),
      isTrue,
    );
    expect(_lines(s).any((String l) => l.contains('stash')), isFalse);
    expect(
      _lines(s).any((String l) => l.contains('checkout --force')),
      isFalse,
    );
    expect(_lines(s).any((String l) => l.contains('just test')), isFalse);
  });

  test(
    'an unreachable host is probed twice, reports unreachable and runs nothing',
    () async {
      final RecordingShell s = _shell()
        ..on(
          _isProbe,
          const ProcResult(
            255,
            '',
            'ssh: connect to host win port 22: Timed out',
          ),
        );
      final RemoteRun run = await _checkout(s).run('just test');

      expect(run.reachable, isFalse);
      expect(run.result, isNull);
      final List<String> lines = _lines(s);
      expect(lines, hasLength(2));
      expect(lines.every((String l) => l.endsWith(' win exit')), isTrue);
    },
  );

  test('a timed-out probe counts as a failed contact: retried once, then '
      'unreachable', () async {
    final RecordingShell s = _shell()
      ..on(_isProbe, const ProcResult(ProcResult.timedOutCode, '', ''));
    final RemoteRun run = await _checkout(s).run('just test');

    expect(run.reachable, isFalse);
    expect(_lines(s), hasLength(2));
    expect(_lines(s).every((String l) => l.endsWith(' win exit')), isTrue);
  });

  test('one failed probe is retried and the command then runs', () async {
    final RecordingShell s = _shell()
      ..onEach(_isProbe, const <ProcResult>[
        ProcResult(255, '', 'ssh: connect to host win port 22: Timed out'),
        _ok,
      ]);
    final RemoteRun run = await _checkout(s).run('just test');

    expect(run.reachable, isTrue);
    expect(run.result?.ok, isTrue);
    expect(
      _lines(s).where((String l) => l.endsWith(' win exit')),
      hasLength(2),
    );
    expect(_lines(s).any((String l) => l.contains('just test')), isTrue);
  });

  test('a push that fails after a good probe is reachable, reports the push '
      'stderr in notes and runs no remote step', () async {
    final RecordingShell s = _shell()
      ..on(
        (String e, List<String> a) =>
            e == 'git' && _line(e, a).contains(' push '),
        const ProcResult(128, '', 'fatal: could not read from remote'),
      );
    final RemoteRun run = await _checkout(s).run('just test');

    expect(run.reachable, isTrue);
    expect(run.result?.exitCode, 128);
    expect(
      run.notes.any((String n) => n.contains('could not read from remote')),
      isTrue,
    );
    expect(
      _lines(s).any(
        (String l) =>
            l.contains('symbolic-ref') ||
            l.contains('checkout') ||
            l.contains('just test'),
      ),
      isFalse,
    );
  });

  test('a push that fails with 255 after a good probe is not treated as '
      'unreachable', () async {
    final RecordingShell s = _shell()
      ..on(
        (String e, List<String> a) =>
            e == 'git' && _line(e, a).contains(' push '),
        const ProcResult(
          255,
          '',
          'ssh: connect to host win port 22: Timed out',
        ),
      );
    final RemoteRun run = await _checkout(s).run('just test');

    expect(run.reachable, isTrue);
    expect(run.result?.ok, isFalse);
    expect(_lines(s).any((String l) => l.contains('just test')), isFalse);
  });

  group('remote refs are quoted and output is cleaned', () {
    test('a pwsh restore quotes the branch and the stash ref', () async {
      final RecordingShell s = _shell(dirty: true);
      await _checkout(s).run('just test');

      final List<String> cmds = _remoteCommands(s);
      expect(
        _hasCommand(cmds, "git stash pop --index 'stash@{0}'"),
        isTrue,
        reason: cmds.join('\n'),
      );
      expect(
        _hasCommand(cmds, "git checkout --force 'main'"),
        isTrue,
        reason: cmds.join('\n'),
      );
    });

    test('a zsh restore quotes the branch and the stash ref inside its '
        'script', () async {
      final RecordingShell s = _shell(dirty: true);
      await _checkout(s, _mac).run('just test');

      final List<String> cmds = _remoteCommands(s);
      expect(
        _hasCommand(cmds, "git stash pop --index 'stash@{0}'"),
        isTrue,
        reason: cmds.join('\n'),
      );
      expect(
        _hasCommand(cmds, "git checkout --force 'main'"),
        isTrue,
        reason: cmds.join('\n'),
      );
    });

    test('a failed stash pop note keeps the output but drops ssh banner '
        'lines', () async {
      final RecordingShell s = _shell(dirty: true)
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'stash pop'),
          const ProcResult(
            1,
            '** WARNING: connection is not using a post-quantum key exchange\n'
                'conflict in lib/a.dart',
            '** This session may be vulnerable to "store now, decrypt later"\n',
          ),
        );
      final RemoteRun run = await _checkout(s).run('just test');

      expect(
        run.notes.any((String n) => n.contains('conflict in lib/a.dart')),
        isTrue,
        reason: run.notes.join('\n'),
      );
      expect(
        run.notes.any(
          (String n) => n.split('\n').any((String l) => l.startsWith('** ')),
        ),
        isFalse,
        reason: run.notes.join('\n'),
      );
    });

    test('a branch name with a single quote aborts the restore before the '
        'checkout is touched, with a note', () async {
      final RecordingShell s = _shell()
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'symbolic-ref'),
          const ProcResult(0, "it's\n", ''),
        );
      final RemoteRun run = await _checkout(s).run('just test');

      expect(run.result?.ok, isFalse);
      expect(run.notes, isNotEmpty);
      final List<String> cmds = _remoteCommands(s);
      expect(
        cmds.any(
          (String c) => c.contains('checkout --force') && c.contains("it's"),
        ),
        isFalse,
        reason: cmds.join('\n'),
      );
      expect(cmds.any((String c) => c.contains('just test')), isFalse);
    });
  });

  group('timeout kill', () {
    test(
      'a pwsh main command records its pid in the checkout before it runs',
      () async {
        final RecordingShell s = _shell();
        await _checkout(s).run('just test');

        final String main = s.calls
            .map(((String, List<dynamic>) c) => remoteCommandText(c.$2.last))
            .firstWhere((String t) => t.endsWith('; just test'));
        expect(
          main,
          r'$PID | Set-Content .dart_tool/agentctl-gate.pid; just test',
        );
      },
    );

    test('a zsh main command records its shell pid in the checkout before it '
        'runs', () async {
      final RecordingShell s = _shell();
      await _checkout(s, _mac).run('just test');

      expect(
        _lines(s).any(
          (String l) =>
              l.contains(r'echo $$ > .dart_tool/agentctl-gate.pid; just test'),
        ),
        isTrue,
      );
    });

    test('a timed out pwsh command kills its tree by the pid in the file, '
        'before the branch is restored', () async {
      final RecordingShell s = _shell(dirty: true)
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'just test'),
          const ProcResult(ProcResult.timedOutCode, '', ''),
        )
        ..on(_isPidRead, const ProcResult(0, '4242\n', ''))
        ..on((String e, List<String> a) => _sshHas(e, a, 'taskkill'), _ok);
      await _checkout(s).run('just test');

      _inOrder(s, <String>[
        'just test',
        'taskkill /T /F /PID 4242',
        "checkout --force 'main'",
        'stash pop --index',
      ]);
      final int k = s.calls.indexWhere(
        ((String, List<dynamic>) c) => _isKill(c.$1, c.$2),
      );
      expect(remoteCommandText(s.calls[k].$2.last), 'taskkill /T /F /PID 4242');
    });

    test('a timed out zsh command terminates its children, then its shell, by '
        'the pid in the file, before the branch is restored', () async {
      final RecordingShell s = _shell(dirty: true)
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'just test'),
          const ProcResult(ProcResult.timedOutCode, '', ''),
        )
        ..on(_isPidRead, const ProcResult(0, '4242\n', ''))
        ..on((String e, List<String> a) => _sshHas(e, a, 'pkill'), _ok);
      await _checkout(s, _mac).run('just test');

      _inOrder(s, <String>[
        'just test',
        'pkill -TERM -P 4242; kill -TERM 4242',
        "checkout --force 'main'",
        'stash pop --index',
      ]);
    });

    test('a failed kill is noted, and the restore still runs', () async {
      final RecordingShell s = _shell(dirty: true)
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'just test'),
          const ProcResult(ProcResult.timedOutCode, '', ''),
        )
        ..on(_isPidRead, const ProcResult(0, '4242\n', ''))
        ..on(
          (String e, List<String> a) => _sshHas(e, a, 'taskkill'),
          const ProcResult(1, '', 'access denied'),
        );
      final RemoteRun run = await _checkout(s).run('just test');

      expect(
        run.notes.any(
          (String n) => RegExp('kill', caseSensitive: false).hasMatch(n),
        ),
        isTrue,
      );
      _inOrder(s, <String>['taskkill', "checkout --force 'main'"]);
      expect(
        _lines(s).any((String l) => l.contains('stash pop --index')),
        isTrue,
      );
    });

    test('a command that finishes runs no kill step', () async {
      final RecordingShell s = _shell()
        ..on(_isPidRead, const ProcResult(0, '4242\n', ''));
      await _checkout(s).run('just test');

      expect(_lines(s).any((String l) => l.contains('taskkill')), isFalse);
      expect(_lines(s).any((String l) => l.contains('pkill')), isFalse);
      expect(
        s.calls.where(((String, List<dynamic>) c) => _isKill(c.$1, c.$2)),
        isEmpty,
      );
    });
  });
}
