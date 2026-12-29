library;

import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/protected_paths.dart';
import 'package:fpdart/fpdart.dart' show Option;
import 'package:path/path.dart' as p;

export '../../workspace/domain/protected_paths.dart' show protectedPaths;

class SandboxLayout {
  const SandboxLayout({
    required this.worktree,
    required this.gitCommonDir,
    required this.sdk,
    required this.home,
    this.hostSockets = const <String>[],
    this.allowAllUnixSockets = false,
    this.sdkEntries = const <String>[],
  });

  final String worktree;

  final String gitCommonDir;

  final String sdk;
  final String home;

  final List<String> hostSockets;

  /// ponytail: Applies the Ubuntu AppArmor workaround
  /// (`needsUnixSocketWorkaround`), since without it Claude Code's seccomp
  /// filter blocks every Unix socket.
  final bool allowAllUnixSockets;

  final List<String> sdkEntries;

  /// ponytail: Keeps `flutter` and `dart` caches out of any read-allowed
  /// parent, because an allowed ancestor is mounted read-only over its
  /// children.
  List<String> get writableCaches => <String>[
    sdk,
    p.posix.join(home, '.dartServer'),
    p.posix.join(home, '.dart-tool'),
    p.posix.join(home, '.config', 'flutter'),
  ];

  List<String> get readOnlyToolchain => <String>[
    p.posix.join(home, '.pub-cache'),
  ];

  List<String> get toolchainWriteDenies => <String>{
    for (final String rel in <String>[
      for (final String e in sdkEntries)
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
      p.posix.join(sdk, rel),
  }.toList();
}

List<String> listSdkEntries(String sdk, {required FileStore files}) => <String>[
  for (final String dir in <String>['', 'bin'])
    if (files.type(p.posix.join(sdk, dir)) == EntryType.directory)
      for (final FileEntry e in files.list(p.posix.join(sdk, dir)).orThrow())
        p.posix.join(dir, p.basename(e.path)),
]..sort();

List<String> hostSocketCandidates(
  Option<int> userId,
  Iterable<String> tmpNames,
) => userId.match(
  () => <String>[],
  (int uid) => <String>[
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
    for (final String n in tmpNames)
      if (n.startsWith('ssh-')) '/tmp/$n',
  ],
);

/// ponytail: Works around Ubuntu's AppArmor profile, which breaks Claude Code's
/// seccomp helper by forbidding the nested user namespace it unshares; the
/// probe verdict is `nestedUsernsBlocked`.
bool needsUnixSocketWorkaround(
  String? sysctl, {
  bool nestedUsernsBlocked = false,
}) => sysctl?.trim() == '1' || nestedUsernsBlocked;

/// ponytail: Denies only the children of a protected directory that exist at
/// launch and are not on the way to agentctl's own directory; a child created
/// later is not denied here and `Repo.protectedChanges` must halt on it.
List<String> _toolDenies(String wt, String rel, FileStore files) {
  final String own = HostProfile.current.agentctlDir;
  final String dir = p.posix.join(wt, rel);
  return <String>[
    if (files.type(dir) == EntryType.directory)
      for (final FileEntry e in files.list(dir).orThrow())
        if (p.posix.join(rel, p.basename(e.path)) case final String child
            when child != own)
          ..._denyChild(wt, child, own, files),
    p.posix.join(wt, own, 'analysis_options.yaml'),
  ];
}

List<String> _denyChild(String wt, String child, String own, FileStore files) =>
    own.startsWith('$child/')
    ? _toolDenies(wt, child, files)
    : <String>[p.posix.join(wt, child)];

List<String> _toolingOutside(String wt) => <String>[
  for (final String dir in <String>[
    HostProfile.current.agentctlDir,
    HostProfile.current.wsRunnerDir,
  ])
    if (p.isAbsolute(dir) && !p.isWithin(wt, dir)) dir,
];

List<String> _protectedAbs(
  SandboxLayout l,
  FileStore files, {
  required bool selfHosting,
}) {
  final String wt = l.worktree;
  return <String>[
    for (final String rel in <String>[...protectedPaths, '.git'])
      if (selfHosting &&
          !p.isAbsolute(HostProfile.current.agentctlDir) &&
          HostProfile.current.agentctlDir.startsWith('$rel/'))
        ..._toolDenies(wt, rel, files)
      else
        p.posix.join(wt, rel),
  ];
}

Map<String, Object?> agentSettings(
  SandboxLayout l,
  Role role, {
  required String tooling,
  required FileStore files,
  bool selfHosting = false,
}) {
  final List<String> protectedAbs = _protectedAbs(
    l,
    files,
    selfHosting: selfHosting,
  );
  return <String, Object?>{
    'sandbox': _sandbox(l, role, protectedAbs),
    'permissions': _permissions(l, role, protectedAbs),
    'enabledPlugins': <String, bool>{'dart-lsp@smriti': false},
    'hooks': _hooks(role, tooling),
  };
}

Map<String, Object> _sandbox(
  SandboxLayout l,
  Role role,
  List<String> protectedAbs,
) => <String, Object>{
  'enabled': true,
  'failIfUnavailable': true,
  'allowUnsandboxedCommands': false,
  'autoAllowBashIfSandboxed': true,
  'filesystem': _filesystem(l, role, protectedAbs),
  'network': <String, Object>{
    'allowedDomains': <String>[],
    'strictAllowlist': true,
    'allowAllUnixSockets': l.allowAllUnixSockets,
  },
};

Map<String, List<String>> _filesystem(
  SandboxLayout l,
  Role role,
  List<String> protectedAbs,
) {
  final String wt = l.worktree;
  return <String, List<String>>{
    'denyRead': <String>[
      '~/',
      ...l.hostSockets,
      '$wt/**/.env.prod',
      '$wt/**/.env.staging',
    ],
    'allowRead': <String>[
      wt,
      l.gitCommonDir,
      ...l.readOnlyToolchain,
      ..._toolingOutside(wt),
    ],
    'allowWrite': role.writes ? l.writableCaches : <String>[],
    'denyWrite': <String>[
      ...l.toolchainWriteDenies,
      ...protectedAbs,
      '$wt/**/analysis_options.yaml',
      if (!role.writes) wt,
    ],
  };
}

Map<String, List<String>> _permissions(
  SandboxLayout l,
  Role role,
  List<String> protectedAbs,
) => <String, List<String>>{
  'allow': _allowRules(l.worktree, role),
  'deny': _denyRules(l.worktree, role, protectedAbs),
};

List<String> _allowRules(String wt, Role role) => <String>[
  if (role.writes) ...<String>['Edit(/$wt/**)', 'Write(/$wt/**)'],
  'Read(/$wt/**)',
  'Glob',
  'Grep',
];

List<String> _denyRules(String wt, Role role, List<String> protectedAbs) =>
    <String>[
      'Read(**/.env.prod)',
      'Read(**/.env.staging)',
      'Read(**/tls/**)',
      'Bash(secretspec get:*)',
      'Bash(secretspec export:*)',
      'Bash(secretspec run:*)',
      'Bash(secretspec import:*)',
      'Bash(bw:*)',
      'Bash(bws:*)',
      'Bash(secret-tool:*)',
      'Bash(security:*)',
      if (role.writes) 'Read(/$wt/.agent/runs/**)',
      for (final String path in protectedAbs) ...<String>[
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
    ];

Map<String, List<Map<String, Object>>> _hooks(Role role, String tooling) {
  String hook(String name) => '"${p.posix.join(tooling, name)}"';

  return <String, List<Map<String, Object>>>{
    'SessionStart': <Map<String, List<Map<String, String>>>>[
      <String, List<Map<String, String>>>{
        'hooks': <Map<String, String>>[
          <String, String>{
            'type': 'command',
            'command': hook('session_start.sh'),
          },
        ],
      },
    ],
    'PreToolUse': <Map<String, Object>>[
      <String, Object>{
        'matcher': 'Bash',
        'hooks': <Map<String, String>>[
          <String, String>{'type': 'command', 'command': hook('pre_bash.sh')},
        ],
      },
      <String, Object>{
        'matcher': 'Read',
        'hooks': <Map<String, String>>[
          <String, String>{'type': 'command', 'command': hook('pre_read.sh')},
        ],
      },
      if (role.writes)
        <String, Object>{
          'matcher': 'Edit|Write|MultiEdit|NotebookEdit',
          'hooks': <Map<String, String>>[
            <String, String>{'type': 'command', 'command': hook('pre_edit.sh')},
          ],
        },
    ],
    if (role.writes) ...<String, List<Map<String, Object>>>{
      'PostToolUse': <Map<String, Object>>[
        <String, Object>{
          'matcher': 'Edit|Write|MultiEdit',
          'hooks': <Map<String, Object>>[
            <String, Object>{
              'type': 'command',
              'command': hook('post_edit.sh'),
              'timeout': 300,
            },
          ],
        },
      ],
    },
  };
}
