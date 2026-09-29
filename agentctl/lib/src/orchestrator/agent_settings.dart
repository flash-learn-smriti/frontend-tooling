/// The `--settings` file every agent launches with: the Claude Code sandbox
/// confining Bash to the worktree, permission rules for the file tools, and the
/// workflow hooks. The baseline was verified on 2026-09-28; see the "Sandbox
/// findings" in `docs/workflow/workflow_sandbox_findings.md` before changing any hole.
library;

import 'package:path/path.dart' as p;

import 'roles.dart';

/// Worktree paths no agent may write: the workflow's own tooling, the plan,
/// the docs agents are steered by, and analyzer configuration.
const protectedPaths = [
  'tool',
  '.claude',
  '.github',
  'docs',
  'justfile',
  'CLAUDE.md',
  'AGENTS.md',
  'melos.yaml',
  'analysis_options.yaml',
];

class SandboxLayout {
  const SandboxLayout({
    required this.worktree,
    required this.gitCommonDir,
    required this.sdk,
    required this.home,
    this.hostSockets = const [],
    this.allowAllUnixSockets = false,
  });

  final String worktree;

  /// The repository's shared git dir; a worktree's own git dir lives inside it.
  final String gitCommonDir;

  /// Resolved Flutter SDK root. It writes its own `bin/cache` on every call.
  final String sdk;
  final String home;

  /// Existing [hostSocketCandidates], read-denied.
  final List<String> hostSockets;

  /// The Ubuntu AppArmor workaround ([needsUnixSocketWorkaround]). Without it
  /// Claude Code's seccomp filter blocks every Unix socket.
  final bool allowAllUnixSockets;

  /// Caches `flutter` and `dart` write to. Never under a read-allowed parent:
  /// an allowed ancestor is mounted read-only over its children.
  List<String> get writableCaches => [
    sdk,
    p.join(home, '.pub-cache'),
    p.join(home, '.dartServer'),
    p.join(home, '.dart-tool'),
    p.join(home, '.config', 'flutter'),
  ];
}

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

/// Ubuntu's AppArmor profile breaks Claude Code's seccomp helper (finding 1)
/// when unprivileged user namespaces are restricted; [sysctl] is
/// `/proc/sys/kernel/apparmor_restrict_unprivileged_userns`, null if absent.
bool needsUnixSocketWorkaround(String? sysctl) => sysctl?.trim() == '1';

Map<String, Object?> agentSettings(SandboxLayout l, Role role) {
  final wt = l.worktree;
  String abs(String rel) => p.join(wt, rel);
  final protectedAbs = [for (final rel in protectedPaths) abs(rel)];
  final hooks = abs('tool/agentctl/hooks');
  String hook(String name) => '"$hooks/$name"';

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
        'allowRead': [wt, l.gitCommonDir],
        'allowWrite': role.writes ? l.writableCaches : <String>[],
        'denyWrite': [
          ...protectedAbs,
          '$wt/**/analysis_options.yaml',
          if (!role.writes) wt,
        ],
      },
      'network': {
        'allowedDomains': ['pub.dev', 'storage.googleapis.com'],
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
                'timeout': 180,
              },
            ],
          },
        ],
      },
    },
  };
}
