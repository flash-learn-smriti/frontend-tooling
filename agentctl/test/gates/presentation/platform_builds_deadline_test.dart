import 'dart:async';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/data/remote_checkout.dart';
import 'package:agentctl/src/gates/presentation/platform_gates.dart';
import 'package:agentctl/src/workspace/domain/platforms.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:test/test.dart';

import '../../support/platforms_fixture.dart';

const String _web = 'just build-gate web';
const String _linux = 'just build-gate linux';
const String _android = 'just build-gate android';
const String _windows = 'just build-gate windows';

/// Local runners whose calls complete only when the test completes them, with
/// the timeout each one was given.
class _Local {
  final List<String> started = <String>[];
  final Map<String, Duration?> timeouts = <String, Duration?>{};
  final Map<String, Completer<ProcResult>> pending =
      <String, Completer<ProcResult>>{};

  LocalRunner get runner => (String command, {Duration? timeout}) {
    started.add(command);
    timeouts[command] = timeout;
    final Completer<ProcResult> c = Completer<ProcResult>();
    pending[command] = c;
    return c.future;
  };

  void finish(String command, [ProcResult r = const ProcResult(0, '', '')]) =>
      pending[command]!.complete(r);
}

/// A remote runner whose calls complete only when the test completes them.
class _Remote {
  final Map<String, Duration?> timeouts = <String, Duration?>{};
  final Map<String, Completer<RemoteRun>> pending =
      <String, Completer<RemoteRun>>{};

  RemoteRunner get runner =>
      (PlatformHost host, String command, {Duration? timeout}) {
        timeouts[command] = timeout;
        final Completer<RemoteRun> c = Completer<RemoteRun>();
        pending[command] = c;
        return c.future;
      };

  void finish(String command) => pending[command]!.complete(
    const RemoteRun(reachable: true, result: ProcResult(0, '', '')),
  );
}

PlatformsConfig _buildsOf() => platformsOf('''
hosts:
  win: {ssh: win, shell: pwsh, dir: Projects/smriti-mono/frontend}
builds:
  - {name: web, run: just build-gate web}
  - {name: linux, run: just build-gate linux}
  - {name: android, run: just build-gate android}
  - {name: windows, host: win, run: just build-gate windows}
''');

Future<void> _settle() => Future<void>.delayed(Duration.zero);

// lint-allow: smriti/test-mirror — the deadline cases of platform_gates.dart, beside its other tests
void main() {
  group('platformBuildsGate deadline', () {
    test('every local build gets the time left of one shared deadline, never '
        'more than what is left', () async {
      DateTime t = DateTime.utc(2026);
      final _Local local = _Local();
      final _Remote remote = _Remote();
      final Future<GateResult> gate = platformBuildsGate(
        _buildsOf(),
        remote.runner,
        local.runner,
        timeout: const Duration(minutes: 10),
        now: () => t,
      );
      await _settle();
      expect(local.timeouts[_web], const Duration(minutes: 10));

      t = t.add(const Duration(minutes: 4));
      local.finish(_web);
      await _settle();
      expect(local.timeouts[_linux], const Duration(minutes: 6));

      t = t.add(const Duration(minutes: 5));
      local.finish(_linux);
      await _settle();
      expect(local.timeouts[_android], const Duration(minutes: 1));

      local.finish(_android);
      remote.finish(_windows);
      await gate;
    });

    test('the remote build starts with the whole budget, at the same time as '
        'the local builds', () async {
      final _Local local = _Local();
      final _Remote remote = _Remote();
      final Future<GateResult> gate = platformBuildsGate(
        _buildsOf(),
        remote.runner,
        local.runner,
        timeout: const Duration(minutes: 10),
        now: () => DateTime.utc(2026),
      );
      await _settle();

      expect(remote.timeouts[_windows], const Duration(minutes: 10));
      local.finish(_web);
      await _settle();
      local.finish(_linux);
      await _settle();
      local.finish(_android);
      remote.finish(_windows);
      await gate;
    });

    test('once the deadline has passed, the remaining local builds are failed '
        'with a skipped detail and never run', () async {
      DateTime t = DateTime.utc(2026);
      final _Local local = _Local();
      final _Remote remote = _Remote();
      final Future<GateResult> gate = platformBuildsGate(
        _buildsOf(),
        remote.runner,
        local.runner,
        timeout: const Duration(minutes: 10),
        now: () => t,
      );
      await _settle();

      t = t.add(const Duration(minutes: 11));
      local.finish(_web);
      await _settle();
      remote.finish(_windows);

      final GateResult r = await gate;

      expect(local.started, <String>[_web]);
      expect(r.ok, isFalse);
      expect(r.data['checks'], <String, bool>{
        'build:web': true,
        'build:linux': false,
        'build:android': false,
        'build:windows': true,
      });
      expect(
        r.details['build:linux'],
        'skipped: platform-builds deadline reached',
      );
      expect(
        r.details['build:android'],
        'skipped: platform-builds deadline reached',
      );
    });

    test('without a budget no local build gets a timeout', () async {
      final _Local local = _Local();
      final _Remote remote = _Remote();
      final Future<GateResult> gate = platformBuildsGate(
        _buildsOf(),
        remote.runner,
        local.runner,
      );
      await _settle();

      expect(local.timeouts[_web], isNull);
      local.finish(_web);
      await _settle();
      local.finish(_linux);
      await _settle();
      local.finish(_android);
      remote.finish(_windows);
      await gate;
    });
  });
}
