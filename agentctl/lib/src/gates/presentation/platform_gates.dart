import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/remote_run.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';

typedef RemoteRunner = Future<RemoteRun> Function(
  PlatformHost host,
  String command, {
  Duration? timeout,
});

typedef LocalRunner = Future<ProcResult> Function(
  String command, {
  Duration? timeout,
});

final RegExp _packageHeader = RegExp(r'^(\S+)  \(.*\)$');

Future<GateResult> remoteTestsGate(
  PlatformsConfig cfg,
  RemoteRunner run, {
  Duration? timeout,
}) async {
  final List<PlatformHost> hosts = <PlatformHost>[
    for (final String name in cfg.tests) _hostNamed(cfg, name),
  ];
  final List<RemoteRun> runs = await Future.wait(<Future<RemoteRun>>[
    for (final PlatformHost host in hosts)
      run(host, cfg.testCommand, timeout: timeout),
  ]);
  final _Board board = _Board('remote-tests');
  final Map<String, List<String>> failingPackages = <String, List<String>>{};
  for (int i = 0; i < hosts.length; i++) {
    final PlatformHost host = hosts[i];
    final RemoteRun r = runs[i];
    board.remote('test:${host.name}', host, r);
    final ProcResult? result = r.result;
    if (r.reachable && result != null && !result.ok) {
      failingPackages.addAll(_failingPackages(host.name, result.output));
    }
  }
  return board.result(
    'remote-tests green: ${hosts.map((PlatformHost h) => h.name).join(', ')}',
    extra: <String, Object?>{
      if (failingPackages.isNotEmpty) 'failing_packages': failingPackages,
    },
  );
}

Future<GateResult> platformBuildsGate(
  PlatformsConfig cfg,
  RemoteRunner run,
  LocalRunner local, {
  Duration? timeout,
}) async {
  final _Board board = _Board('platform-builds');

  Future<void> remoteBuild(PlatformCommand build, PlatformHost host) async {
    board.remote(
      'build:${build.name}',
      host,
      await run(host, build.run, timeout: timeout),
    );
  }

  Future<void> localBuilds() async {
    for (final PlatformCommand build in cfg.builds) {
      if (build.host == null) {
        board.local(
          'build:${build.name}',
          await local(build.run, timeout: timeout),
        );
      }
    }
  }

  await Future.wait(<Future<void>>[
    localBuilds(),
    for (final PlatformCommand build in cfg.builds)
      if (build.host case final PlatformHost host?) remoteBuild(build, host),
  ]);
  return board.result(
    'platform-builds green: ${cfg.builds.map((PlatformCommand b) => b.name).join(', ')}',
  );
}

Future<GateResult> routeWalkGate(
  PlatformsConfig cfg,
  RemoteRunner run,
  LocalRunner local, {
  Duration? timeout,
}) async {
  final PlatformCommand? walk = cfg.routeWalk;
  if (walk == null) {
    return GateResult(
      'route-walk',
      ok: true,
      summary: 'skipped: no route_walk',
    );
  }
  final _Board board = _Board('route-walk');
  final PlatformHost? host = walk.host;
  if (host == null) {
    board.local('route-walk:local', await local(walk.run, timeout: timeout));
  } else {
    board.remote(
      'route-walk:${host.name}',
      host,
      await run(host, walk.run, timeout: timeout),
    );
  }
  return board.result('route-walk green: ${host?.name ?? 'local'}');
}

PlatformHost _hostNamed(PlatformsConfig cfg, String name) =>
    cfg.hosts[name] ??
    (throw GateError('platforms names undeclared host "$name"'));

Map<String, List<String>> _failingPackages(String host, String output) {
  final Map<String, List<String>> packages = <String, List<String>>{};
  String? current;
  bool summary = false;
  for (final String line in output.split('\n')) {
    if (line.startsWith('TESTS FAILED')) {
      summary = true;
      continue;
    }
    if (!summary) {
      continue;
    }
    final RegExpMatch? header = _packageHeader.firstMatch(line);
    if (header != null) {
      current = '$host:${header.group(1)}';
      packages[current] = <String>[];
    } else if (current != null &&
        line.startsWith('    ') &&
        !line.trimLeft().startsWith('(')) {
      packages[current]!.add(line.trim());
    }
  }
  return packages;
}

class _Board {
  _Board(this.gate);

  final String gate;
  final Map<String, bool> checks = <String, bool>{};
  final Map<String, Object?> details = <String, Object?>{};
  final List<String> unreachable = <String>[];

  void remote(String check, PlatformHost host, RemoteRun run) {
    final ProcResult? result = run.result;
    if (!run.reachable || result == null) {
      unreachable.add(host.name);
      checks[check] = false;
      details[check] = '${host.name} is unreachable over ssh';
    } else {
      checks[check] = result.ok;
      if (!result.ok) {
        details[check] = tail(result.output);
      }
    }
    if (run.notes.isNotEmpty) {
      details['restore:${host.name}'] = run.notes.join('\n');
    }
  }

  void local(String check, ProcResult result) {
    checks[check] = result.ok;
    if (!result.ok) {
      details[check] = tail(result.output);
    }
  }

  GateResult result(
    String green, {
    Map<String, Object?> extra = const <String, Object?>{},
  }) {
    final List<String> failed = <String>[
      for (final MapEntry<String, bool> e in checks.entries)
        if (!e.value) e.key,
    ];
    return GateResult(
      gate,
      ok: failed.isEmpty,
      summary: failed.isEmpty ? green : 'failed: ${failed.join(', ')}',
      data: <String, Object?>{
        'checks': checks,
        if (unreachable.isNotEmpty) 'unreachable': unreachable,
        ...extra,
      },
      details: details,
    );
  }
}
