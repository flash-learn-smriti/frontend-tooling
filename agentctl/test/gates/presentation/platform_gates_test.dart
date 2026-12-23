import 'dart:async';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/data/remote_checkout.dart';
import 'package:agentctl/src/gates/presentation/platform_gates.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:test/test.dart';

import '../../support/platforms_fixture.dart';

const PlatformHost _mac = PlatformHost(
  name: 'mac',
  ssh: 'mac',
  shell: RemoteShell.zsh,
  dir: 'Projects/smriti-mono/frontend',
);

const PlatformHost _win = PlatformHost(
  name: 'win',
  ssh: 'win',
  shell: RemoteShell.pwsh,
  dir: 'Projects/smriti-mono/frontend',
);

const String _failingWinTests = '''
  feature_deck       PASS (735 tests)
  feature_core       FAIL

---------------- output: feature_core ----------------
00:01 +1 -2: core adds
  test/core_test.dart 12:5 [E]
  Expected: 3
  Actual: 2

================================================================
TESTS FAILED  (1/2 packages)
================================================================
feature_core  (packages/feature_core)
    core adds
    core subtracts
''';

/// A remote runner whose calls complete only when the test completes them.
class _Fake {
  final List<(PlatformHost, String)> calls = <(PlatformHost, String)>[];
  final Map<String, Completer<RemoteRun>> pending =
      <String, Completer<RemoteRun>>{};

  RemoteRunner get runner =>
      (PlatformHost host, String command, {Duration? timeout}) {
        calls.add((host, command));
        final Completer<RemoteRun> c = Completer<RemoteRun>();
        pending['${host.name}|$command'] = c;
        return c.future;
      };

  void finish(String host, String command, RemoteRun run) =>
      pending['$host|$command']!.complete(run);
}

class _Local {
  final List<String> started = <String>[];
  final Map<String, Completer<ProcResult>> pending =
      <String, Completer<ProcResult>>{};

  LocalRunner get runner => (String command, {Duration? timeout}) {
    started.add(command);
    final Completer<ProcResult> c = Completer<ProcResult>();
    pending[command] = c;
    return c.future;
  };
}

RemoteRun _ok([String out = '']) =>
    RemoteRun(reachable: true, result: ProcResult(0, out, ''));

RemoteRun _red(String out) =>
    RemoteRun(reachable: true, result: ProcResult(1, out, ''));

const RemoteRun _down = RemoteRun(reachable: false);

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('remoteTestsGate', () {
    test('runs the test command on every test host at the same time', () async {
      final _Fake remote = _Fake();

      final Future<GateResult> gate = remoteTestsGate(
        platformsOf(),
        remote.runner,
      );
      await _settle();

      expect(remote.calls, <(PlatformHost, String)>[
        (_mac, 'just test'),
        (_win, 'just test'),
      ], reason: 'win must start before mac completes');
      remote
        ..finish('mac', 'just test', _ok())
        ..finish('win', 'just test', _ok());
      expect((await gate).ok, isTrue);
    });

    test(
      'a green run reports one test check per host and a green summary',
      () async {
        final _Fake remote = _Fake();
        final Future<GateResult> gate = remoteTestsGate(
          platformsOf(),
          remote.runner,
        );
        await _settle();
        remote
          ..finish('mac', 'just test', _ok())
          ..finish('win', 'just test', _ok());

        final GateResult r = await gate;

        expect(r.gate, 'remote-tests');
        expect(r.ok, isTrue);
        expect(r.summary, 'remote-tests green: mac, win');
        expect(r.data['checks'], <String, bool>{
          'test:mac': true,
          'test:win': true,
        });
        expect(r.data.containsKey('unreachable'), isFalse);
      },
    );

    test('a red host fails the gate, names its check and carries the output '
        'tail in details', () async {
      final _Fake remote = _Fake();
      final Future<GateResult> gate = remoteTestsGate(
        platformsOf(),
        remote.runner,
      );
      await _settle();
      remote
        ..finish('mac', 'just test', _ok())
        ..finish('win', 'just test', _red(_failingWinTests));

      final GateResult r = await gate;

      expect(r.ok, isFalse);
      expect(r.summary, 'failed: test:win');
      expect(r.data['checks'], <String, bool>{
        'test:mac': true,
        'test:win': false,
      });
      expect(r.details['test:win'], contains('Expected: 3'));
      expect(r.details.containsKey('test:mac'), isFalse);
    });

    test(
      'failing_packages names each failing package on its host with its '
      'failing tests; a package with no names maps to an empty list',
      () async {
        final _Fake remote = _Fake();
        final Future<GateResult> gate = remoteTestsGate(
          platformsOf(),
          remote.runner,
        );
        await _settle();
        remote
          ..finish('mac', 'just test', _ok())
          ..finish('win', 'just test', _red(_failingWinTests));

        final GateResult r = await gate;

        expect(r.data['failing_packages'], <String, List<String>>{
          'win:feature_core': <String>['core adds', 'core subtracts'],
        });
      },
    );

    test(
      'a failed package with no parsed names maps to an empty list',
      () async {
        final _Fake remote = _Fake();
        final Future<GateResult> gate = remoteTestsGate(
          platformsOf(),
          remote.runner,
        );
        await _settle();
        remote
          ..finish(
            'mac',
            'just test',
            _red(
              '  feature_core       FAIL\n\n'
              '---------------- output: feature_core ----------------\n'
              'loading test/core_test.dart failed\n\n'
              'TESTS FAILED  (1/2 packages)\n'
              'feature_core  (packages/feature_core)\n'
              '    (no test names — the package failed to build; see its output above)\n',
            ),
          )
          ..finish('win', 'just test', _ok());

        final GateResult r = await gate;

        expect(r.data['failing_packages'], <String, List<String>>{
          'mac:feature_core': <String>[],
        });
      },
    );

    test(
      'an unreachable host is listed under unreachable and fails the gate',
      () async {
        final _Fake remote = _Fake();
        final Future<GateResult> gate = remoteTestsGate(
          platformsOf(),
          remote.runner,
        );
        await _settle();
        remote
          ..finish('mac', 'just test', _ok())
          ..finish('win', 'just test', _down);

        final GateResult r = await gate;

        expect(r.ok, isFalse);
        expect(r.data['unreachable'], <String>['win']);
        expect(r.data['checks'], containsPair('test:win', false));
      },
    );

    test('restore notes from a remote checkout go into details and do not flip '
        'ok', () async {
      final _Fake remote = _Fake();
      final Future<GateResult> gate = remoteTestsGate(
        platformsOf(),
        remote.runner,
      );
      await _settle();
      remote
        ..finish('mac', 'just test', _ok())
        ..finish(
          'win',
          'just test',
          const RemoteRun(
            reachable: true,
            result: ProcResult(0, '', ''),
            notes: <String>['left the stash "agentctl-gate" on win'],
          ),
        );

      final GateResult r = await gate;

      expect(r.ok, isTrue, reason: r.summary);
      expect(
        r.details['restore:win'],
        contains('left the stash "agentctl-gate" on win'),
      );
    });
  });

  group('platformBuildsGate', () {
    PlatformsConfig buildsOf() => platformsOf('''
hosts:
  win: {ssh: win, shell: pwsh, dir: Projects/smriti-mono/frontend}
builds:
  - {name: web, run: just build-gate web}
  - {name: linux, run: just build-gate linux}
  - {name: android, run: just build-gate android}
  - {name: windows, host: win, run: just build-gate windows}
''');

    test('local builds run one after another in config order', () async {
      final _Local local = _Local();
      final _Fake remote = _Fake();
      final Future<GateResult> gate = platformBuildsGate(
        buildsOf(),
        remote.runner,
        local.runner,
      );
      await _settle();

      expect(local.started, <String>['just build-gate web']);

      local.pending['just build-gate web']!.complete(
        const ProcResult(0, '', ''),
      );
      await _settle();
      expect(local.started, <String>[
        'just build-gate web',
        'just build-gate linux',
      ]);

      local.pending['just build-gate linux']!.complete(
        const ProcResult(0, '', ''),
      );
      await _settle();
      expect(local.started, hasLength(3));

      local.pending['just build-gate android']!.complete(
        const ProcResult(0, '', ''),
      );
      remote.finish('win', 'just build-gate windows', _ok());
      final GateResult r = await gate;
      expect(r.ok, isTrue, reason: r.summary);
    });

    test('a failing local build does not stop the later builds; every result '
        'is reported', () async {
      final _Local local = _Local();
      final _Fake remote = _Fake();
      final Future<GateResult> gate = platformBuildsGate(
        buildsOf(),
        remote.runner,
        local.runner,
      );
      await _settle();
      local.pending['just build-gate web']!.complete(
        const ProcResult(1, 'web broke', ''),
      );
      await _settle();
      local.pending['just build-gate linux']!.complete(
        const ProcResult(0, '', ''),
      );
      await _settle();
      local.pending['just build-gate android']!.complete(
        const ProcResult(0, '', ''),
      );
      remote.finish('win', 'just build-gate windows', _ok());

      final GateResult r = await gate;

      expect(r.gate, 'platform-builds');
      expect(r.ok, isFalse);
      expect(r.data['checks'], <String, bool>{
        'build:web': false,
        'build:linux': true,
        'build:android': true,
        'build:windows': true,
      });
      expect(r.details['build:web'], contains('web broke'));
    });

    test(
      'the remote build runs at the same time as the local sequence',
      () async {
        final _Local local = _Local();
        final _Fake remote = _Fake();
        final Future<GateResult> gate = platformBuildsGate(
          buildsOf(),
          remote.runner,
          local.runner,
        );
        await _settle();

        expect(local.started, <String>['just build-gate web']);
        expect(remote.calls, <(PlatformHost, String)>[
          (_win, 'just build-gate windows'),
        ], reason: 'windows must not wait for the local builds');

        for (final String c in <String>[
          'just build-gate web',
          'just build-gate linux',
          'just build-gate android',
        ]) {
          local.pending[c]!.complete(const ProcResult(0, '', ''));
          await _settle();
        }
        remote.finish('win', 'just build-gate windows', _ok());
        expect((await gate).ok, isTrue);
      },
    );

    test('an unreachable remote build is listed under unreachable and fails '
        'the gate', () async {
      final _Local local = _Local();
      final _Fake remote = _Fake();
      final Future<GateResult> gate = platformBuildsGate(
        buildsOf(),
        remote.runner,
        local.runner,
      );
      await _settle();
      remote.finish('win', 'just build-gate windows', _down);
      for (final String c in <String>[
        'just build-gate web',
        'just build-gate linux',
        'just build-gate android',
      ]) {
        local.pending[c]!.complete(const ProcResult(0, '', ''));
        await _settle();
      }

      final GateResult r = await gate;

      expect(r.ok, isFalse);
      expect(r.data['unreachable'], <String>['win']);
      expect(r.data['checks'], containsPair('build:windows', false));
    });

    test(
      'a failing build carries the tail of its output, at most 60 lines',
      () async {
        final _Local local = _Local();
        final _Fake remote = _Fake();
        final Future<GateResult> gate = platformBuildsGate(
          buildsOf(),
          remote.runner,
          local.runner,
        );
        await _settle();
        final String long = <String>[for (int i = 1; i <= 100; i++) 'line $i']
            .join('\n');
        local.pending['just build-gate web']!.complete(ProcResult(1, long, ''));
        await _settle();
        for (final String c in <String>[
          'just build-gate linux',
          'just build-gate android',
        ]) {
          local.pending[c]!.complete(const ProcResult(0, '', ''));
          await _settle();
        }
        remote.finish('win', 'just build-gate windows', _ok());

        final GateResult r = await gate;

        final String detail = r.details['build:web']! as String;
        expect(detail.split('\n').length, lessThanOrEqualTo(60));
        expect(detail, contains('line 100'));
        expect(detail, isNot(contains('line 1\n')));
      },
    );

    test('a remote build receives its host and its run command', () async {
      final _Local local = _Local();
      final _Fake remote = _Fake();
      final Future<GateResult> gate = platformBuildsGate(
        buildsOf(),
        remote.runner,
        local.runner,
      );
      await _settle();
      for (final String c in <String>[
        'just build-gate web',
        'just build-gate linux',
        'just build-gate android',
      ]) {
        local.pending[c]!.complete(const ProcResult(0, '', ''));
        await _settle();
      }
      remote.finish('win', 'just build-gate windows', _ok());
      await gate;

      expect(remote.calls.single.$1.name, 'win');
      expect(remote.calls.single.$2, 'just build-gate windows');
    });
  });

  group('routeWalkGate', () {
    test(
      'runs the route walk on its host and reports route-walk:<host>',
      () async {
        final _Fake remote = _Fake();
        final Future<GateResult> gate = routeWalkGate(
          platformsOf(),
          remote.runner,
          (String c, {Duration? timeout}) => throw StateError('local: $c'),
        );
        await _settle();
        expect(remote.calls.single.$1.name, 'win');
        expect(remote.calls.single.$2, 'just route-walk');
        remote.finish('win', 'just route-walk', _ok());

        final GateResult r = await gate;

        expect(r.gate, 'route-walk');
        expect(r.ok, isTrue);
        expect(r.data['checks'], <String, bool>{'route-walk:win': true});
      },
    );

    test('a route walk without a host runs locally and reports '
        'route-walk:local', () async {
      final _Local local = _Local();
      final PlatformsConfig cfg = platformsOf('''
hosts: {}
route_walk: {name: route-walk, run: just route-walk}
''');

      final Future<GateResult> gate = routeWalkGate(
        cfg,
        _Fake().runner,
        local.runner,
      );
      await _settle();
      expect(local.started, <String>['just route-walk']);
      local.pending['just route-walk']!.complete(const ProcResult(0, '', ''));

      final GateResult r = await gate;

      expect(r.ok, isTrue);
      expect(r.data['checks'], <String, bool>{'route-walk:local': true});
    });

    test(
      'a failing route walk is a false check with its output tail in details',
      () async {
        final _Fake remote = _Fake();
        final Future<GateResult> gate = routeWalkGate(
          platformsOf(),
          remote.runner,
          (String c, {Duration? timeout}) => throw StateError('local: $c'),
        );
        await _settle();
        remote.finish('win', 'just route-walk', _red('the cart screen threw'));

        final GateResult r = await gate;

        expect(r.ok, isFalse);
        expect(r.data['checks'], <String, bool>{'route-walk:win': false});
        expect(r.details['route-walk:win'], contains('the cart screen threw'));
      },
    );

    test(
      'an unreachable host is listed under unreachable and fails the gate',
      () async {
        final _Fake remote = _Fake();
        final Future<GateResult> gate = routeWalkGate(
          platformsOf(),
          remote.runner,
          (String c, {Duration? timeout}) => throw StateError('local: $c'),
        );
        await _settle();
        remote.finish('win', 'just route-walk', _down);

        final GateResult r = await gate;

        expect(r.ok, isFalse);
        expect(r.data['unreachable'], <String>['win']);
      },
    );

    test('without a route walk config the gate is skipped and green', () async {
      final PlatformsConfig cfg = platformsOf('hosts: {}\n');
      final _Fake remote = _Fake();
      final _Local local = _Local();

      final GateResult r = await routeWalkGate(
        cfg,
        remote.runner,
        local.runner,
      );

      expect(r.ok, isTrue);
      expect(r.summary, contains('skipped'));
      expect(remote.calls, isEmpty);
      expect(local.started, isEmpty);
    });
  });
}
