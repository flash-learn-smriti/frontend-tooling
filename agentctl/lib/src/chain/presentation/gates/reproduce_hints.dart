import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';

/// The fixer's section for red checks that ran on another machine: the exact
/// ssh command that reruns each one there. Checks are `test:<host>`,
/// `route-walk:<label>` or `build:<name>`.
String reproduceOnHosts(List<GateOutcome> failures, PlatformsConfig? cfg) {
  if (cfg == null) {
    return '';
  }
  final Set<String> red = <String>{
    for (final GateOutcome g in failures) ..._redChecks(g),
  };
  final List<String> lines = <String>[
    for (final String check in red)
      if (_reproduction(check, cfg) case final String line) line,
  ];
  return lines.isEmpty
      ? ''
      : 'These checks ran on another machine. Reproduce one there before you '
            'fix it: the fixer runs on Linux and may ssh to the host.\n'
            '${lines.join('\n')}';
}

Iterable<String> _redChecks(GateOutcome g) {
  final Object? checks = g.json['checks'];
  if (checks is! Map<Object?, Object?>) {
    return const <String>[];
  }
  return <String>[
    for (final MapEntry<Object?, Object?> e in checks.entries)
      if (e.value == false) '${e.key}',
  ];
}

String? _reproduction(String check, PlatformsConfig cfg) {
  final int at = check.indexOf(':');
  if (at < 0) {
    return null;
  }
  final String kind = check.substring(0, at);
  final String name = check.substring(at + 1);
  final (PlatformHost, String)? target = switch (kind) {
    'test' => _hostRun(cfg.hosts[name], cfg.testCommand),
    'route-walk' => _walkOn(cfg, name),
    'build' => _buildOn(cfg, name),
    _ => null,
  };
  if (target == null) {
    return null;
  }
  final (PlatformHost host, String run) = target;
  return '- `$check` is red on ${host.name} (runs `$run`). Rerun it there: '
      '`ssh ${host.ssh} ${_quote(remoteInvocation(host, run))}`';
}

(PlatformHost, String)? _hostRun(PlatformHost? host, String run) =>
    host == null || run.isEmpty ? null : (host, run);

(PlatformHost, String)? _walkOn(PlatformsConfig cfg, String name) {
  for (final PlatformCommand walk in cfg.routeWalks) {
    if (routeWalkLabel(walk) == name) {
      return _hostRun(walk.host, walk.run);
    }
  }
  for (final PlatformCommand walk in cfg.routeWalks) {
    if (walk.host?.name == name) {
      return _hostRun(walk.host, walk.run);
    }
  }
  return null;
}

(PlatformHost, String)? _buildOn(PlatformsConfig cfg, String name) {
  for (final PlatformCommand build in cfg.builds) {
    final PlatformHost? host = build.host;
    if (build.name == name && host != null) {
      return (host, build.run);
    }
  }
  return null;
}

String _quote(String s) => "'${s.replaceAll("'", r"'\''")}'";
