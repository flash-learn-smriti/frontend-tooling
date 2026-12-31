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
  _Fake({this.throwing = const <String>{}});

  /// The `host|command` keys whose runner throws instead of running.
  final Set<String> throwing;
  final List<(PlatformHost, String)> calls = <(PlatformHost, String)>[];
  final Map<String, Duration?> timeouts = <String, Duration?>{};
  final Map<String, Completer<RemoteRun>> pending =
      <String, Completer<RemoteRun>>{};

  RemoteRunner get runner =>
      (PlatformHost host, String command, {Duration? timeout}) {
        calls.add((host, command));
        timeouts['${host.name}|$command'] = timeout;
        if (throwing.contains('${host.name}|$command')) {
          throw StateError('ssh exploded: ${host.name}');
        }
        final Completer<RemoteRun> c = Completer<RemoteRun>();
        pending['${host.name}|$command'] = c;
        return c.future;
      };

  void finish(String host, String command, RemoteRun run) =>
      pending['$host|$command']!.complete(run);
}

class _Local {
  _Local({this.throwing = const <String>{}});

  /// The commands whose runner throws instead of running.
  final Set<String> throwing;
  final List<String> started = <String>[];
  final Map<String, Duration?> timeouts = <String, Duration?>{};
  final Map<String, Completer<ProcResult>> pending =
      <String, Completer<ProcResult>>{};

  LocalRunner get runner => (String command, {Duration? timeout}) {
    started.add(command);
    timeouts[command] = timeout;
    if (throwing.contains(command)) {
      throw StateError('no shell for $command');
    }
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

/// A ws_runner failure summary with the rerun hints it prints after each
/// failing package: `re-run:` lines, a bundle that did not compile, its member
/// files, and the `…and N more` overflow. None of them is a test name.
const String _noisyWinTests = '''
  feature_core       FAIL

---------------- output: feature_core ----------------
00:01 +0 -2: core adds [E]
  test/core_test.dart 12:5 [E]
  Expected: 3
================================================================
TESTS FAILED  (2/3 packages)
================================================================
feature_core  (packages/feature_core)
    core adds
    core subtracts
    re-run: cd packages/feature_core && flutter test test/core_test.dart
    bundle .ws_bundle_1.dart failed to compile; a member file is the culprit:
      test/a_test.dart
      test/b_test.dart
    …and 3 more
    re-run: cd packages/feature_core && flutter test
feature_ui  (packages/feature_ui)
    re-run: cd packages/feature_ui && flutter test
    ...and 2 more
    (no test names — the package failed to build; see its output above)
''';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

PlatformsConfig _buildsOf() => platformsOf('''
hosts:
  win: {ssh: win, shell: pwsh, dir: Projects/smriti-mono/frontend}
builds:
  - {name: web, run: just build-gate web}
  - {name: linux, run: just build-gate linux}
  - {name: android, run: just build-gate android}
  - {name: windows, host: win, run: just build-gate windows}
''');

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

    test('route walks on two hosts start together and each reports '
        'route-walk:<host>', () async {
      final _Fake remote = _Fake();
      final PlatformsConfig cfg = platformsOf('''
hosts:
  mac: {ssh: mac, shell: zsh, dir: d}
  win: {ssh: win, shell: pwsh, dir: d}
route_walk:
  - {host: win, run: just route-walk}
  - {host: mac, run: just route-walk}
''');

      final Future<GateResult> gate = routeWalkGate(
        cfg,
        remote.runner,
        (String c, {Duration? timeout}) => throw StateError('local: $c'),
      );
      await _settle();
      expect(
        remote.calls.map(((PlatformHost, String) c) => c.$1.name),
        <String>['win', 'mac'],
      );
      remote
        ..finish('win', 'just route-walk', _ok())
        ..finish('mac', 'just route-walk', _red('the deck page threw'));

      final GateResult r = await gate;

      expect(r.ok, isFalse);
      expect(r.data['checks'], <String, bool>{
        'route-walk:win': true,
        'route-walk:mac': false,
      });
      expect(r.details['route-walk:mac'], contains('the deck page threw'));
    });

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

    for (final bool succeeds in <bool>[true, false]) {
      test(
        'named web walk reports its own check on ${succeeds ? 'success' : 'failure'}',
        () async {
          final PlatformsConfig cfg = platformsOf('''
hosts: {}
route_walk: {name: web, run: just SIZES=desktop route-walk-web}
''');
          final _Local local = _Local();
          final Future<GateResult> gate = routeWalkGate(
            cfg,
            _Fake().runner,
            local.runner,
          );
          await _settle();
          expect(local.started, <String>['just SIZES=desktop route-walk-web']);
          local.pending['just SIZES=desktop route-walk-web']!.complete(
            ProcResult(succeeds ? 0 : 1, succeeds ? '' : 'web page threw', ''),
          );
          final GateResult result = await gate;
          expect(result.ok, succeeds);
          expect(result.data['checks'], <String, bool>{
            'route-walk:web': succeeds,
          });
          expect(result.summary, contains('web'));
          if (!succeeds) {
            expect(
              result.details['route-walk:web'],
              contains('web page threw'),
            );
          }
        },
      );
    }

    test(
      'named remote route walk reports its name and failure output',
      () async {
        final _Fake remote = _Fake();
        final PlatformsConfig cfg = platformsOf('''
hosts:
  mac: {ssh: mac, shell: zsh, dir: d}
route_walk: {name: web, host: mac, run: just route-walk-web}
''');
        final Future<GateResult> gate = routeWalkGate(
          cfg,
          remote.runner,
          _Local().runner,
        );
        await _settle();
        remote.finish('mac', 'just route-walk-web', _red('browser failed'));
        final GateResult result = await gate;
        expect(result.ok, isFalse);
        expect(result.data['checks'], <String, bool>{'route-walk:web': false});
        expect(result.details['route-walk:web'], contains('browser failed'));
      },
    );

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

  group('resilience', () {
    test('a remote runner that throws is a false check with its error in '
        'details, and the other host is still reported', () async {
      final _Fake remote = _Fake(throwing: <String>{'win|just test'});
      final Future<GateResult> gate = remoteTestsGate(
        platformsOf(),
        remote.runner,
      );
      await _settle();
      remote.finish('mac', 'just test', _ok());

      final GateResult r = await gate;

      expect(r.ok, isFalse);
      expect(r.summary, 'failed: test:win');
      expect(r.data['checks'], <String, bool>{
        'test:mac': true,
        'test:win': false,
      });
      expect(r.details['test:win'], contains('ssh exploded: win'));
      expect(r.details.containsKey('test:mac'), isFalse);
    });

    test('a remote build that throws is a false check with its error in '
        'details, and the local builds still run', () async {
      final _Local local = _Local();
      final _Fake remote = _Fake(
        throwing: <String>{'win|just build-gate windows'},
      );
      final Future<GateResult> gate = platformBuildsGate(
        _buildsOf(),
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

      final GateResult r = await gate;

      expect(r.ok, isFalse);
      expect(r.data['checks'], <String, bool>{
        'build:web': true,
        'build:linux': true,
        'build:android': true,
        'build:windows': false,
      });
      expect(r.details['build:windows'], contains('ssh exploded: win'));
    });

    test('a local build that throws is a false check with its error in '
        'details, and the next local build still runs', () async {
      final _Local local = _Local(throwing: <String>{'just build-gate web'});
      final _Fake remote = _Fake();
      final Future<GateResult> gate = platformBuildsGate(
        _buildsOf(),
        remote.runner,
        local.runner,
      );
      await _settle();

      expect(local.started, contains('just build-gate linux'));
      local.pending['just build-gate linux']!.complete(
        const ProcResult(0, '', ''),
      );
      await _settle();
      local.pending['just build-gate android']!.complete(
        const ProcResult(0, '', ''),
      );
      remote.finish('win', 'just build-gate windows', _ok());

      final GateResult r = await gate;

      expect(r.ok, isFalse);
      expect(r.data['checks'], <String, bool>{
        'build:web': false,
        'build:linux': true,
        'build:android': true,
        'build:windows': true,
      });
      expect(r.details['build:web'], contains('no shell for'));
    });
  });

  group('CRLF and rerun noise in remote test output', () {
    test('output with CRLF line endings, as ssh -tt produces, yields the same '
        'failing packages and test names as LF output', () async {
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
          _red(_failingWinTests.replaceAll('\n', '\r\n')),
        );

      final GateResult r = await gate;

      expect(r.data['failing_packages'], <String, List<String>>{
        'win:feature_core': <String>['core adds', 'core subtracts'],
      });
    });

    test('rerun hints, a bundle that did not compile, its member files, the '
        'overflow line and parenthesised notes are not test names', () async {
      final _Fake remote = _Fake();
      final Future<GateResult> gate = remoteTestsGate(
        platformsOf(),
        remote.runner,
      );
      await _settle();
      remote
        ..finish('mac', 'just test', _ok())
        ..finish('win', 'just test', _red(_noisyWinTests));

      final GateResult r = await gate;

      expect(r.data['failing_packages'], <String, List<String>>{
        'win:feature_core': <String>['core adds', 'core subtracts'],
        'win:feature_ui': <String>[],
      });
    });
  });

  group('restore visibility', () {
    test('a restore note from a remote test host is named in the summary, '
        'with the host, and ok stays true', () async {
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
            notes: <String>[
              'stash pop of "agentctl-gate-x" on win failed: conflict',
            ],
          ),
        );

      final GateResult r = await gate;

      expect(r.ok, isTrue);
      expect(r.summary, contains('restore'));
      expect(r.summary, contains('win'));
    });

    test(
      'a restore note from a route walk host is named in the summary too',
      () async {
        final _Fake remote = _Fake();
        final Future<GateResult> gate = routeWalkGate(
          platformsOf(),
          remote.runner,
          (String c, {Duration? timeout}) => throw StateError('local: $c'),
        );
        await _settle();
        remote.finish(
          'win',
          'just route-walk',
          const RemoteRun(
            reachable: true,
            result: ProcResult(0, '', ''),
            notes: <String>['restoring main on win failed: cannot restore'],
          ),
        );

        final GateResult r = await gate;

        expect(r.ok, isTrue);
        expect(r.summary, contains('restore'));
        expect(r.summary, contains('win'));
      },
    );
  });

  group('verdict JSON', () {
    test(
      'the remote-tests verdict JSON carries the failure tail under details',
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

        expect(
          r.toJson()['details'],
          containsPair('test:win', contains('Expected: 3')),
        );
      },
    );
  });
}
