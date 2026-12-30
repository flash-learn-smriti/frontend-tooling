import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:yaml/yaml.dart';

/// The shell a remote host runs commands in.
enum RemoteShell { zsh, pwsh }

/// A machine that runs the platform tiers over ssh, in the user's own checkout.
@immutable
class PlatformHost {
  const PlatformHost({
    required this.name,
    required this.ssh,
    required this.shell,
    required this.dir,
  });

  final String name;

  /// The ssh destination, e.g. an alias from `~/.ssh/config`.
  final String ssh;

  final RemoteShell shell;

  /// The checkout, relative to the remote home directory.
  final String dir;

  @override
  bool operator ==(Object other) =>
      other is PlatformHost &&
      other.name == name &&
      other.ssh == ssh &&
      other.shell == shell &&
      other.dir == dir;

  @override
  int get hashCode => Object.hash(name, ssh, shell, dir);
}

/// One command of a platform tier. `host` is null when it runs locally.
class PlatformCommand {
  const PlatformCommand({required this.name, required this.run, this.host});

  final String name;
  final String run;
  final PlatformHost? host;
}

/// The verdict label for a route walk, preserving legacy host-based labels.
String routeWalkLabel(PlatformCommand walk) =>
    walk.name == 'route-walk' ? walk.host?.name ?? 'local' : walk.name;

/// The `agentctl: platforms:` section of the host's `tooling.yaml`.
class PlatformsConfig {
  const PlatformsConfig({
    required this.hosts,
    required this.tests,
    required this.testCommand,
    required this.builds,
    this.routeWalks = const <PlatformCommand>[],
  });

  final Map<String, PlatformHost> hosts;

  /// Hosts that run [testCommand] besides the local sandbox run.
  final List<String> tests;

  final String testCommand;

  final List<PlatformCommand> builds;

  /// Each runs the route walk on its host, or locally when it has none.
  final List<PlatformCommand> routeWalks;
}

/// Reads the `platforms:` map. A malformed entry throws a [FormatException].
PlatformsConfig parsePlatforms(YamlMap node) {
  final Map<String, PlatformHost> hosts = _parseHosts(node['hosts']);

  final List<String> tests = _names(node['tests'], 'tests');
  for (final String t in tests) {
    _hostNamed(hosts, t, 'platforms.tests');
  }
  final Object? testCommand = node['test_command'];

  final List<PlatformCommand> builds = _parseBuilds(node['builds'], hosts);
  final List<PlatformCommand> routeWalks = _parseRouteWalks(
    node['route_walk'],
    hosts,
  );
  return PlatformsConfig(
    hosts: hosts,
    tests: tests,
    testCommand: testCommand == null
        ? 'just deps && just codegen && just test'
        : _text(node, 'test_command', 'platforms'),
    builds: builds,
    routeWalks: routeWalks,
  );
}

Map<String, PlatformHost> _parseHosts(Object? raw) {
  final Map<String, PlatformHost> hosts = <String, PlatformHost>{};
  if (raw != null) {
    for (final MapEntry<Object?, Object?> e in _map(raw, 'hosts').entries) {
      hosts['${e.key}'] = _host('${e.key}', e.value);
    }
  }
  return hosts;
}

PlatformHost _hostNamed(
  Map<String, PlatformHost> hosts,
  String name,
  String where,
) =>
    hosts[name] ??
    (throw FormatException('$where names undeclared host "$name"'));

List<PlatformCommand> _parseBuilds(
  Object? raw,
  Map<String, PlatformHost> hosts,
) => <PlatformCommand>[
  if (raw != null)
    for (final Object? b in _list(raw, 'builds'))
      _command(b, 'platforms.builds', hosts),
];

List<PlatformCommand> _parseRouteWalks(
  Object? raw,
  Map<String, PlatformHost> hosts,
) {
  final List<PlatformCommand> routeWalks = <PlatformCommand>[
    for (final Object? w in _routeWalkEntries(raw))
      _command(w, 'platforms.route_walk', hosts, name: 'route-walk'),
  ];
  _checkRouteWalkHosts(routeWalks);
  return routeWalks;
}

List<Object?> _routeWalkEntries(Object? raw) => switch (raw) {
  null => const <Object?>[],
  final List<Object?> many => many,
  final Object one => <Object?>[one],
};

void _checkRouteWalkHosts(List<PlatformCommand> routeWalks) {
  final Set<String> walkHosts = <String>{};
  final Set<String> labels = <String>{};
  for (final PlatformCommand w in routeWalks) {
    if (!walkHosts.add(w.host?.name ?? 'local')) {
      throw FormatException(
        'platforms.route_walk runs twice on ${w.host?.name ?? 'local'}',
      );
    }
    if (!labels.add(routeWalkLabel(w))) {
      throw FormatException(
        'platforms.route_walk has duplicate check ${routeWalkLabel(w)}',
      );
    }
  }
}

/// The ssh argument that runs [command] in [host]'s checkout, in its shell.
String remoteInvocation(PlatformHost host, String command) =>
    switch (host.shell) {
      RemoteShell.zsh => _zshInvocation(host, command),
      RemoteShell.pwsh => _pwshInvocation(host, command),
    };

String _zshInvocation(PlatformHost host, String command) {
  final String script = 'cd ~/${host.dir} && $command'.replaceAll("'", r"'\''");
  return "zsh -lic '$script'";
}

String _pwshInvocation(PlatformHost host, String command) {
  final List<int> bytes = <int>[
    for (final int unit in command.codeUnits) ...<int>[unit & 0xff, unit >> 8],
  ];
  return 'Set-Location ~/${host.dir}; mise exec -- pwsh -NoProfile '
      '-EncodedCommand ${base64Encode(bytes)}';
}

PlatformHost _host(String name, Object? raw) {
  final Map<Object?, Object?> m = _map(raw, 'platforms.hosts.$name');
  final String ssh = _text(m, 'ssh', 'platforms.hosts.$name');
  final String dir = _text(m, 'dir', 'platforms.hosts.$name');
  final String shell = _text(m, 'shell', 'platforms.hosts.$name');
  final RemoteShell? parsed = switch (shell) {
    'zsh' => RemoteShell.zsh,
    'pwsh' => RemoteShell.pwsh,
    _ => null,
  };
  if (parsed == null) {
    throw FormatException(
      'platforms.hosts.$name.shell must be zsh or pwsh, not "$shell"',
    );
  }
  return PlatformHost(name: name, ssh: ssh, shell: parsed, dir: dir);
}

PlatformCommand _command(
  Object? raw,
  String where,
  Map<String, PlatformHost> hosts, {
  String? name,
}) {
  final Map<Object?, Object?> m = _map(raw, where);
  final String commandName = name != null && !m.containsKey('name')
      ? name
      : _text(m, 'name', where);
  final String run = _text(m, 'run', where);
  final Object? host = m['host'];
  if (host == null) {
    return PlatformCommand(name: commandName, run: run);
  }
  final PlatformHost? target = hosts['$host'];
  if (target == null) {
    throw FormatException('$where names undeclared host "$host"');
  }
  return PlatformCommand(name: commandName, run: run, host: target);
}

Map<Object?, Object?> _map(Object? raw, String where) {
  if (raw is! Map<Object?, Object?>) {
    throw FormatException('$where must be a map');
  }
  return raw;
}

List<Object?> _list(Object? raw, String where) {
  if (raw is! List<Object?>) {
    throw FormatException('$where must be a list');
  }
  return raw;
}

List<String> _names(Object? raw, String where) => raw == null
    ? const <String>[]
    : <String>[for (final Object? e in _list(raw, where)) '$e'];

String _text(Map<Object?, Object?> m, String key, String where) {
  final Object? v = m[key];
  if (v == null || '$v'.trim().isEmpty) {
    throw FormatException('$where.$key is required');
  }
  return '$v';
}
