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
      _remote(run, host, cfg.testCommand, timeout),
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
  DateTime Function()? now,
}) async {
  final _Board board = _Board('platform-builds');
  final DateTime Function() clock = now ?? _elapsedClock();
  final DateTime? deadline = timeout == null ? null : clock().add(timeout);

  Future<void> remoteBuild(PlatformCommand build, PlatformHost host) async {
    board.remote(
      'build:${build.name}',
      host,
      await _remote(run, host, build.run, timeout),
    );
  }

  Future<void> localBuild(PlatformCommand build) async {
    final String check = 'build:${build.name}';
    if (deadline == null) {
      board.local(check, await _local(local, build.run, null));
      return;
    }
    final Duration left = deadline.difference(clock());
    if (left <= Duration.zero) {
      board.skipped(check, 'skipped: platform-builds deadline reached');
      return;
    }
    board.local(check, await _local(local, build.run, left));
  }

  Future<void> localBuilds() async {
    for (final PlatformCommand build in cfg.builds) {
      if (build.host == null) {
        await localBuild(build);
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
  if (cfg.routeWalks.isEmpty) {
    return GateResult(
      'route-walk',
      ok: true,
      summary: 'skipped: no route_walk',
    );
  }
  final _Board board = _Board('route-walk');
  Future<void> walkOn(PlatformCommand walk) async {
    final PlatformHost? host = walk.host;
    if (host == null) {
      board.local('route-walk:local', await _local(local, walk.run, timeout));
    } else {
      board.remote(
        'route-walk:${host.name}',
        host,
        await _remote(run, host, walk.run, timeout),
      );
    }
  }

  await Future.wait(<Future<void>>[
    for (final PlatformCommand walk in cfg.routeWalks) walkOn(walk),
  ]);
  final String where = cfg.routeWalks
      .map((PlatformCommand w) => w.host?.name ?? 'local')
      .join(', ');
  return board.result('route-walk green: $where');
}

Future<RemoteRun> _remote(
  RemoteRunner run,
  PlatformHost host,
  String command,
  Duration? timeout,
) async {
  try {
    return await run(host, command, timeout: timeout);
  } on Object catch (e) {
    return RemoteRun(
      reachable: true,
      result: ProcResult(1, '', '$command could not run on ${host.name}: $e'),
    );
  }
}

Future<ProcResult> _local(
  LocalRunner local,
  String command,
  Duration? timeout,
) async {
  try {
    return await local(command, timeout: timeout);
  } on Object catch (e) {
    return ProcResult(1, '', '$command could not run: $e');
  }
}

DateTime Function() _elapsedClock() {
  final Stopwatch watch = Stopwatch()..start();
  final DateTime origin = DateTime.utc(2000);
  return () => origin.add(watch.elapsed);
}

PlatformHost _hostNamed(PlatformsConfig cfg, String name) =>
    cfg.hosts[name] ??
    (throw GateError('platforms names undeclared host "$name"'));

Map<String, List<String>> _failingPackages(String host, String output) {
  final Map<String, List<String>> packages = <String, List<String>>{};
  String? current;
  bool summary = false;
  for (final String line in output.replaceAll('\r\n', '\n').split('\n')) {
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
    } else if (current != null && _isTestName(line)) {
      packages[current]!.add(line.trim());
    }
  }
  return packages;
}

bool _isTestName(String line) {
  if (!line.startsWith('    ') || line.startsWith('     ')) {
    return false;
  }
  final String text = line.trim();
  return !text.startsWith('(') &&
      !text.startsWith('re-run:') &&
      !text.startsWith('…and') &&
      !text.startsWith('...and') &&
      !text.startsWith('bundle ');
}

class _Board {
  _Board(this.gate);

  final String gate;
  final Map<String, bool> checks = <String, bool>{};
  final Map<String, Object?> details = <String, Object?>{};
  final List<String> unreachable = <String>[];
  final List<String> restored = <String>[];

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
      restored.add(host.name);
    }
  }

  void local(String check, ProcResult result) {
    checks[check] = result.ok;
    if (!result.ok) {
      details[check] = tail(result.output);
    }
  }

  void skipped(String check, String reason) {
    checks[check] = false;
    details[check] = reason;
  }

  GateResult result(
    String green, {
    Map<String, Object?> extra = const <String, Object?>{},
  }) {
    final List<String> failed = <String>[
      for (final MapEntry<String, bool> e in checks.entries)
        if (!e.value) e.key,
    ];
    final String verdict = failed.isEmpty
        ? green
        : 'failed: ${failed.join(', ')}';
    return GateResult(
      gate,
      ok: failed.isEmpty,
      summary: restored.isEmpty
          ? verdict
          : '$verdict; restore notes on ${restored.join(', ')}',
      data: <String, Object?>{
        'checks': checks,
        if (unreachable.isNotEmpty) 'unreachable': unreachable,
        if (details.isNotEmpty) 'details': details,
        ...extra,
      },
      details: details,
    );
  }
}
