/// The `--settings` file every agent launches with: the Claude Code sandbox
/// confining Bash to the worktree, permission rules for the file tools, and the
/// workflow hooks. The baseline was verified on 2026-09-28; see the "Sandbox
/// findings" in `docs/workflow/workflow_sandbox_findings.md` before changing any hole.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../protected_paths.dart';
import 'roles.dart';

export '../protected_paths.dart' show protectedPaths;

class SandboxLayout {
  const SandboxLayout({
    required this.worktree,
    required this.gitCommonDir,
    required this.sdk,
    required this.home,
    this.hostSockets = const [],
    this.allowAllUnixSockets = false,
    this.sdkEntries = const [],
  });

  final String worktree;

  /// The repository's shared git dir; a worktree's own git dir lives inside it.
  final String gitCommonDir;

  /// Resolved Flutter SDK root. It writes lock and stamp files in its
  /// `bin/cache` on every call (finding 27).
  final String sdk;
  final String home;

  /// Existing [hostSocketCandidates], read-denied.
  final List<String> hostSockets;

  /// The Ubuntu AppArmor workaround ([needsUnixSocketWorkaround]). Without it
  /// Claude Code's seccomp filter blocks every Unix socket.
  final bool allowAllUnixSockets;

  /// The SDK's top-level and `bin/` entries, relative (`.git`, `bin/flutter`):
  /// all of them but `bin/cache` are write-denied.
  final List<String> sdkEntries;

  /// Caches `flutter` and `dart` write to. Never under a read-allowed parent:
  /// an allowed ancestor is mounted read-only over its children (findings 3
  /// and 28). So the whole SDK is here, and all of it but the lock and stamp
  /// files in its `bin/cache` is in [toolchainWriteDenies].
  List<String> get writableCaches => [
    sdk,
    p.join(home, '.dartServer'),
    p.join(home, '.dart-tool'),
    p.join(home, '.config', 'flutter'),
  ];

  /// What the orchestrator and the developer run outside any sandbox:
  /// readable, never writable (W60). The SDK is readable through
  /// [writableCaches].
  List<String> get readOnlyToolchain => [p.join(home, '.pub-cache')];

  /// The SDK paths an agent must not write: every [sdkEntries] but `bin` and
  /// `bin/cache`, and what `flutter` and `dart` execute from `bin/cache`.
  /// Always the executables, the SDK's git dir (the tool runs git in it) and
  /// the version file naming its manifest, whatever [sdkEntries] holds.
  List<String> get toolchainWriteDenies => {
    for (final rel in [
      for (final e in sdkEntries)
        if (e != 'bin' && e != 'bin/cache') e,
      '.git',
      'bin/flutter',
      'bin/dart',
      'bin/internal',
      'packages',
      'bin/cache/dart-sdk',
      'bin/cache/artifacts',
      'bin/cache/pkg',
      'bin/cache/flutter_tools.snapshot',
      'bin/cache/flutter_tools.stamp',
      'bin/cache/flutter.version.json',
      'bin/cache/flutter_web_sdk',
    ])
      p.join(sdk, rel),
  }.toList();
}

/// [sdk]'s top-level and `bin/` entries, for [SandboxLayout.sdkEntries].
List<String> listSdkEntries(String sdk) => [
  for (final dir in ['', 'bin'])
    if (Directory(p.join(sdk, dir)).existsSync())
      for (final e in Directory(p.join(sdk, dir)).listSync())
        p.join(dir, p.basename(e.path)),
]..sort();

/// Unix sockets that reach past the sandbox: D-Bus and systemd --user, the
/// display, SSH and GPG agents, terminal multiplexers (tmux runs commands for
/// anyone who can connect) and container engines (root-equivalent).
/// [tmpNames] are the entries of `/tmp`, for `ssh-agent`'s random directories.
List<String> hostSocketCandidates(int uid, Iterable<String> tmpNames) => [
  '/run/user/$uid',
  '/run/dbus',
  '/tmp/.X11-unix',
  '/tmp/.ICE-unix',
  '/tmp/tmux-$uid',
  '/run/screen',
  '/run/docker.sock',
  '/run/containerd',
  '/run/podman',
  '/run/libvirt',
  '/run/snapd.socket',
  '/run/snapd-snap.socket',
  for (final n in tmpNames)
    if (n.startsWith('ssh-')) '/tmp/$n',
];

/// Ubuntu's AppArmor profile breaks Claude Code's seccomp helper (finding 1):
/// the helper unshares a user namespace inside bubblewrap's, which the
/// profile forbids. [sysctl] is
/// `/proc/sys/kernel/apparmor_restrict_unprivileged_userns`, null if absent;
/// it can read 0 while the profile is loaded (finding 29), so
/// [nestedUsernsBlocked] is the probe's verdict ([probeNestedUserns]).
bool needsUnixSocketWorkaround(
  String? sysctl, {
  bool nestedUsernsBlocked = false,
}) => sysctl?.trim() == '1' || nestedUsernsBlocked;

/// Whether bubblewrap starts here but a second one inside it cannot: what
/// Claude Code's seccomp helper hits under the AppArmor profile. False when
/// bubblewrap itself does not start; the agent sandbox then fails on its own.
Future<bool> probeNestedUserns() async {
  Future<bool> starts(List<String> inner) async {
    try {
      final r = await Process.run('bwrap', [
        '--unshare-user',
        '--dev-bind',
        '/',
        '/',
        ...inner,
      ]);
      return r.exitCode == 0;
    } on ProcessException {
      return false;
    }
  }

  return await starts(['true']) &&
      !await starts([
        'bwrap',
        '--unshare-user',
        '--dev-bind',
        '/',
        '/',
        'true',
      ]);
}

/// What stays denied of `tool/` under self hosting: every child of it but
/// `agentctl`, read from disk, and agentctl's analyzer config. A child created
/// later is not denied here; `Repo.protectedChanges` halts on it.
List<String> _toolDenies(String wt) {
  final tool = Directory(p.join(wt, 'tool'));
  return [
    if (tool.existsSync())
      for (final e in tool.listSync()..sort((a, b) => a.path.compareTo(b.path)))
        if (p.basename(e.path) != 'agentctl') e.path,
    p.join(wt, 'tool/agentctl/analysis_options.yaml'),
  ];
}

/// [tooling] is the snapshot of the hooks taken from HEAD
/// (`StatePaths.toolingDir`); Claude Code runs hooks outside its sandbox.
/// With [selfHosting], `tool/agentctl` is writable (see [protectedPaths]).
Map<String, Object?> agentSettings(
  SandboxLayout l,
  Role role, {
  required String tooling,
  bool selfHosting = false,
}) {
  final wt = l.worktree;
  String abs(String rel) => p.join(wt, rel);
  final protectedAbs = [
    for (final rel in [...protectedPaths, '.git'])
      if (selfHosting && rel == 'tool') ..._toolDenies(wt) else abs(rel),
  ];
  String hook(String name) => '"${p.join(tooling, name)}"';

  return {
    'sandbox': {
      'enabled': true,
      'failIfUnavailable': true,
      'allowUnsandboxedCommands': false,
      'autoAllowBashIfSandboxed': true,
      'filesystem': {
        'denyRead': [
          '~/',
          ...l.hostSockets,
          '$wt/**/.env.prod',
          '$wt/**/.env.staging',
        ],
        'allowRead': [wt, l.gitCommonDir, ...l.readOnlyToolchain],
        'allowWrite': role.writes ? l.writableCaches : <String>[],
        'denyWrite': [
          ...l.toolchainWriteDenies,
          ...protectedAbs,
          '$wt/**/analysis_options.yaml',
          if (!role.writes) wt,
        ],
      },
      'network': {
        // No host at all (W59): `post_edit.sh` resolves dependencies through
        // `agentctl deps`, outside the sandbox.
        'allowedDomains': <String>[],
        'strictAllowlist': true,
        'allowAllUnixSockets': l.allowAllUnixSockets,
      },
    },
    'permissions': {
      'allow': [
        if (role.writes) ...['Edit(/$wt/**)', 'Write(/$wt/**)'],
        'Read(/$wt/**)',
        'Glob',
        'Grep',
      ],
      'deny': [
        'Read(**/.env.prod)',
        'Read(**/.env.staging)',
        'Read(**/env/.env.dev)',
        'Read(**/tls/**)',
        // Gate reports are long; writers get the gist in their brief (W54).
        if (role.writes) 'Read(/$wt/.agent/runs/**)',
        for (final path in protectedAbs) ...[
          'Edit(/$path)',
          'Edit(/$path/**)',
          'Write(/$path)',
          'Write(/$path/**)',
        ],
        'Edit(/$wt/**/analysis_options.yaml)',
        'Write(/$wt/**/analysis_options.yaml)',
        'WebFetch',
        'WebSearch',
        'Agent',
        'Task',
      ],
    },
    'enabledPlugins': {'dart-lsp@smriti': false},
    'hooks': {
      'SessionStart': [
        {
          'hooks': [
            {'type': 'command', 'command': hook('session_start.sh')},
          ],
        },
      ],
      'PreToolUse': [
        {
          'matcher': 'Bash',
          'hooks': [
            {'type': 'command', 'command': hook('pre_bash.sh')},
          ],
        },
        {
          'matcher': 'Read',
          'hooks': [
            {'type': 'command', 'command': hook('pre_read.sh')},
          ],
        },
        if (role.writes)
          {
            'matcher': 'Edit|Write|MultiEdit|NotebookEdit',
            'hooks': [
              {'type': 'command', 'command': hook('pre_edit.sh')},
            ],
          },
      ],
      if (role.writes) ...{
        'PostToolUse': [
          {
            'matcher': 'Edit|Write|MultiEdit',
            'hooks': [
              {
                'type': 'command',
                'command': hook('post_edit.sh'),
                'timeout': 300,
              },
            ],
          },
        ],
      },
    },
  };
}
