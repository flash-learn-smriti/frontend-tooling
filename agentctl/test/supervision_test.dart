import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/agents/data/claude_cli.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart' show Budgets;
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/data/run_sh_launcher.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_process_control.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support/function_clock.dart';
import 'support/posix_only.dart';
import 'support/recording_shell.dart';

final String? _posix = posixOnly(
  'zsh children, sleep and pgrep are POSIX-only',
);

bool _running(String pattern) =>
    Process.runSync('pgrep', <String>['-f', pattern]).exitCode == 0;

/// ponytail: Waits a moment before reporting no match, because the kernel needs
/// time to retire a killed process.
Future<bool> _gone(String pattern) async {
  for (int i = 0; i < 30; i++) {
    if (!_running(pattern)) {
      return true;
    }
    // lint-allow: smriti/wall-clock-wait — the kernel retires real processes on its own clock
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return false;
}

// lint-allow: smriti/test-mirror — process supervision across shell, agents and gates
void main() {
  group('IoShell timeout', skip: _posix, () {
    test('kills the process and answers 124 well within the limit', () async {
      final Stopwatch watch = Stopwatch()..start();
      final ProcResult r = await const IoShell().runWithEnv('sleep', <String>[
        '31337',
      ], timeout: const Duration(seconds: 1));
      expect(r.exitCode, 124);
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
      expect(await _gone('sleep 31337'), isTrue);
    });

    test(
      'takes the whole process group down, grandchildren included',
      () async {
        final ProcResult r = await const IoShell().runWithEnv('zsh', <String>[
          '-c',
          'echo started; sleep 31338 & wait',
        ], timeout: const Duration(seconds: 2));
        expect(r.exitCode, 124);
        expect(r.stdout, contains('started'), reason: 'what was read so far');
        expect(await _gone('sleep 31338'), isTrue);
      },
    );

    test('returns the real result when the process is in time', () async {
      final ProcResult r = await const IoShell().runWithEnv('zsh', <String>[
        '-c',
        'echo out; echo err >&2; exit 3',
      ], timeout: const Duration(seconds: 30));
      expect((r.exitCode, r.stdout.trim(), r.stderr.trim()), (3, 'out', 'err'));
    });
  });

  group('IoShell settle', skip: _posix, () {
    test('kills a process lingering past its settle line and answers 125 with '
        'its output', () async {
      final Stopwatch watch = Stopwatch()..start();
      final ProcResult r = await const IoShell().runWithEnv('zsh', <String>[
        '-c',
        'echo before; echo "the end"; sleep 31339 & wait',
      ], settle: const Settle('the end', grace: Duration(milliseconds: 200)));
      expect(r.exitCode, ProcResult.settledCode);
      expect(r.settled, isTrue);
      expect(r.stdout, allOf(contains('before'), contains('the end')));
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
      expect(await _gone('sleep 31339'), isTrue);
    });

    test('returns the real result when the process exits after its settle '
        'line', () async {
      final ProcResult r = await const IoShell().runWithEnv('zsh', <String>[
        '-c',
        'echo "the end"; exit 3',
      ], settle: const Settle('the end'));
      expect((r.exitCode, r.stdout.trim()), (3, 'the end'));
    });

    test('finds a settle line split across output chunks', () async {
      final ProcResult r = await const IoShell().runWithEnv('zsh', <String>[
        '-c',
        'printf "the e"; sleep 0.3; echo "nd"; sleep 31340 & wait',
      ], settle: const Settle('the end', grace: Duration(milliseconds: 200)));
      expect(r.exitCode, ProcResult.settledCode);
      expect(await _gone('sleep 31340'), isTrue);
    });
  });

  group('Supervisor', () {
    test(
      'stop kills every registered group and refuses new work',
      skip: _posix,
      () async {
        final Supervisor supervisor = Supervisor(
          control: const IoProcessControl(SystemClock()),
        );
        final IoShell shell = IoShell(supervisor: supervisor);
        final Future<ProcResult> running = shell.runWithEnv('zsh', <String>[
          '-c',
          'sleep 31339 & wait',
        ], timeout: const Duration(minutes: 5));
        // lint-allow: smriti/wall-clock-wait — a real child process must start before it is probed
        await Future<void>.delayed(const Duration(milliseconds: 500));
        expect(_running('sleep 31339'), isTrue);
        await supervisor.stop();
        final ProcResult r = await running.timeout(const Duration(seconds: 10));
        expect(r.ok, isFalse);
        expect(await _gone('sleep 31339'), isTrue);
        expect(supervisor.guard, throwsA(isA<Interrupted>()));
        expect(
          () => shell.runWithEnv(
            'true',
            <String>[],
            timeout: const Duration(seconds: 5),
          ),
          throwsA(isA<Interrupted>()),
        );
      },
    );
  });

  group('SandboxedGates', () {
    test('give each gate the timeout of its kind', () async {
      final RecordingShell shell = RecordingShell();
      final SandboxedGates gates = SandboxedGates(
        Workspace('/tmp', shell, files: const IoFileStore()),
        launcher: RunShLauncher(
          shell,
          StatePaths('/tmp/state', files: const IoFileStore()),
        ),
        bin: 'agentctl',
        env: const <String, String>{},
        budgets: const Budgets(stepGateMinutes: 7, workspaceGateMinutes: 31),
      );
      for (final String gate in <String>['green', 'chain-gate', 'bench', 't']) {
        await gates.run(<String>[gate, 'topic']);
      }
      expect(shell.timeouts, <Duration>[
        const Duration(minutes: 7),
        const Duration(minutes: 31),
        const Duration(minutes: 31),
        const Duration(minutes: 7),
      ]);
    });

    test('report a killed gate as timed out', () async {
      final RecordingShell shell = RecordingShell()
        ..on((_, _) => true, const ProcResult(124, 'partial', 'killed'));
      final SandboxedGates gates = SandboxedGates(
        Workspace('/tmp', shell, files: const IoFileStore()),
        launcher: RunShLauncher(
          shell,
          StatePaths('/tmp/state', files: const IoFileStore()),
        ),
        bin: 'agentctl',
        env: const <String, String>{},
      );
      final GateOutcome g = await gates.run(<String>['red', 'topic', '01-01']);
      expect(g.timedOut, isTrue);
      expect(g.ok, isFalse);
    });
  });

  group('runInterruptible', () {
    test(
      'a signal stops the children, records it and exits 130',
      skip: _posix,
      () async {
        final Supervisor supervisor = Supervisor(
          control: const IoProcessControl(SystemClock()),
        );
        final IoShell shell = IoShell(supervisor: supervisor);
        final StreamController<ProcessSignal> signal =
            StreamController<ProcessSignal>();
        addTearDown(signal.close);
        final List<int> exits = <int>[];
        int recorded = 0;
        final Completer<void> exited = Completer<void>();
        final Completer<int> body = Completer<int>();
        final Future<int> run = runInterruptible(
          supervisor: supervisor,
          signals: <Stream<ProcessSignal>>[signal.stream],
          onInterrupt: () => recorded++,
          exitProcess: (int code) {
            exits.add(code);
            exited.complete();
            body.complete(1);
          },
          body: () async {
            await shell.runWithEnv('zsh', <String>[
              '-c',
              'sleep 31341 & wait',
            ], timeout: const Duration(minutes: 5));
            return body.future;
          },
        );
        // lint-allow: smriti/wall-clock-wait — a real child process must start before it is probed
        await Future<void>.delayed(const Duration(milliseconds: 500));
        expect(_running('sleep 31341'), isTrue);
        signal
          ..add(ProcessSignal.sigterm)
          ..add(ProcessSignal.sigint);
        await exited.future.timeout(const Duration(seconds: 15));
        await run;
        expect(exits, <int>[130], reason: 'a second signal changes nothing');
        expect(recorded, greaterThanOrEqualTo(1));
        expect(await _gone('sleep 31341'), isTrue);
      },
    );

    test('a launch refused after the stop ends the run with 130', () async {
      final Supervisor supervisor = Supervisor(
        control: const IoProcessControl(SystemClock()),
      );
      int recorded = 0;
      final int code = await runInterruptible(
        supervisor: supervisor,
        signals: const <Stream<ProcessSignal>>[],
        onInterrupt: () => recorded++,
        body: () async {
          await supervisor.stop();
          supervisor.guard();
          return 0;
        },
      );
      expect(code, 130);
      expect(recorded, 1);
    });

    test(
      'SIGTERM to a real process leaves nothing running and exits 130',
      skip: _posix,
      () async {
        final Process process = await Process.start(
          Platform.resolvedExecutable,
          <String>['test/_interruptible.dart'],
        );
        final Future<List<String>> lines = process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .toList();
        unawaited(process.stderr.drain<void>());
        for (int i = 0; i < 100 && !_running('sleep 31344'); i++) {
          // lint-allow: smriti/wall-clock-wait — polls for a real child process that is not yet running
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }
        expect(_running('sleep 31344'), isTrue);
        process.kill();
        expect(
          await process.exitCode.timeout(const Duration(seconds: 20)),
          interruptedExit,
        );
        expect(await lines, <String>['started', 'recorded']);
        expect(await _gone('sleep 31344'), isTrue);
      },
    );

    test('a run that ends by itself returns its code', () async {
      expect(
        await runInterruptible(
          supervisor: Supervisor(
            control: const IoProcessControl(SystemClock()),
          ),
          signals: const <Stream<ProcessSignal>>[],
          onInterrupt: () => fail('not interrupted'),
          body: () async => 7,
        ),
        7,
      );
    });
  });

  group('ClaudeCli watchdog', skip: _posix, () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_claude_'));
    tearDown(() => dir.deleteSync(recursive: true));

    String script(String body) {
      final File file = File(p.join(dir.path, 'claude'))
        ..writeAsStringSync('#!/usr/bin/env zsh\n$body\n');
      Process.runSync('chmod', <String>['0755', file.path]);
      return file.path;
    }

    ClaudeCli cli(
      String executable, {
      Duration? idle,
      Duration? max,
      void Function()? onActivity,
    }) => ClaudeCli(
      worktree: dir.path,
      baseEnv: <String, String>{'PATH': Platform.environment['PATH']!},
      transcriptPath: (String s) => p.join(dir.path, '$s.jsonl'),
      clock: const SystemClock(),
      control: const IoProcessControl(SystemClock()),
      files: const IoFileStore(),
      executable: executable,
      idleLimit: idle,
      maxLimit: max,
      watchEvery: const Duration(milliseconds: 100),
      onActivity: onActivity,
    );

    const AgentSpec spec = AgentSpec(
      role: 'implementer',
      model: 'm',
      effort: 'low',
      maxTurns: 1,
      sessionId: 's1',
      prompt: 'p',
      systemPrompt: 's',
      settingsFile: 'x',
    );

    test(
      'an agent silent past the idle limit is killed with its children',
      () async {
        final String claude = script(
          'echo \'{"type":"system","subtype":"init","tools":[]}\'\n'
          'sleep 31340 & wait',
        );
        final AgentOutcome o = await cli(
          claude,
          idle: const Duration(seconds: 1),
        ).run(spec).orThrow();
        expect(o.subtype, 'timeout');
        expect(o.isError, isTrue);
        expect(o.watchdog, 'idle');
        expect(await _gone('sleep 31340'), isTrue);
      },
    );

    test(
      'an agent that keeps talking is killed at the wall-clock limit',
      () async {
        final String claude = script(
          'while true; do echo \'{"type":"system","subtype":"tick"}\'; '
          'sleep 0.1; done',
        );
        int lines = 0;
        final AgentOutcome o = await cli(
          claude,
          idle: const Duration(seconds: 30),
          max: const Duration(seconds: 1),
          onActivity: () => lines++,
        ).run(spec).orThrow();
        expect(o.subtype, 'timeout');
        expect(o.watchdog, 'max');
        expect(
          lines,
          greaterThan(3),
          reason: 'every stream line is a heartbeat',
        );
      },
    );

    test('a run that finishes in time is untouched', () async {
      final String result = jsonEncode(<String, Object>{
        'type': 'result',
        'subtype': 'success',
        'session_id': 's1',
        'is_error': false,
        'result': 'ok',
        'num_turns': 1,
      });
      final String claude = script("echo '$result'");
      final AgentOutcome o = await cli(
        claude,
        idle: const Duration(seconds: 30),
        max: const Duration(seconds: 30),
      ).run(spec).orThrow();
      expect(o.subtype, 'success');
      expect(o.watchdog, isNull);
    });
  });

  group('status file', () {
    late Directory dir;
    late String path;
    late DateTime clock;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('agentctl_status_');
      path = p.join(dir.path, 'status.json');
      clock = DateTime.utc(2026, 10, 4, 12);
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Map<String, Object?> read() =>
        jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

    test('update writes who runs what, and since when', () {
      StatusFile(
        path,
        clock: FunctionClock(() => clock, (_) async {}),
        files: const IoFileStore(),
      ).update(
        chain: '01',
        key: '01-01/green',
        role: 'implementer',
        model: 'sonnet',
        state: 'agent',
      );
      expect(read(), <String, Object>{
        'pid': pid,
        'chain': '01',
        'key': '01-01/green',
        'role': 'implementer',
        'model': 'sonnet',
        'state': 'agent',
        'since': '2026-10-04T12:00:00.000Z',
        'last_event': '2026-10-04T12:00:00.000Z',
      });
      expect(
        Directory(dir.path)
            .listSync()
            .map((FileSystemEntity e) => p.basename(e.path)),
        <String>['status.json'],
        reason: 'the temp file was renamed away',
      );
    });

    test('a sleep records until when, and the next state drops it', () {
      final StatusFile status =
          StatusFile(
              path,
              clock: FunctionClock(() => clock, (_) async {}),
              files: const IoFileStore(),
            )
            ..update(state: 'agent', key: 'k')
            ..update(
              state: 'sleeping',
              until: clock.add(const Duration(hours: 1)),
            );
      expect(read()['until'], '2026-10-04T13:00:00.000Z');
      expect(read()['key'], 'k', reason: 'keeps what it already knew');
      status.update(state: 'gate');
      expect(read(), isNot(contains('until')));
    });

    test('touch refreshes last_event at most every 30 seconds', () {
      final StatusFile status = StatusFile(
        path,
        clock: FunctionClock(() => clock, (_) async {}),
        files: const IoFileStore(),
      )..update(state: 'agent', key: 'k');
      clock = clock.add(const Duration(seconds: 10));
      status.touch();
      expect(read()['last_event'], '2026-10-04T12:00:00.000Z');
      clock = clock.add(const Duration(seconds: 25));
      status.touch();
      expect(read()['last_event'], '2026-10-04T12:00:35.000Z');
      expect(read()['since'], '2026-10-04T12:00:00.000Z');
    });

    test('touch tells onWrite only when it wrote', () {
      int writes = 0;
      final StatusFile status = StatusFile(
        path,
        clock: FunctionClock(() => clock, (_) async {}),
        files: const IoFileStore(),
        onWrite: () => writes++,
      )..update(state: 'agent', key: 'k');
      expect(writes, 0, reason: 'an update is not a sign of life');
      clock = clock.add(const Duration(seconds: 10));
      status.touch();
      expect(writes, 0);
      clock = clock.add(const Duration(seconds: 25));
      status.touch();
      expect(writes, 1);
    });

    test('touch before any update writes nothing', () {
      StatusFile(
        path,
        clock: FunctionClock(() => clock, (_) async {}),
        files: const IoFileStore(),
      ).touch();
      expect(File(path).existsSync(), isFalse);
    });

    StatusReport report(Map<String, Object?> s, {bool alive = true}) =>
        renderStatus(
          s,
          now: clock.add(const Duration(seconds: 90)),
          alive: (_) => alive,
        );

    Map<String, Object?> sample(String state, {Map<String, Object?>? extra}) =>
        <String, Object?>{
          'pid': 4242,
          'chain': '01',
          'key': '01-01/green',
          'role': 'implementer',
          'model': 'sonnet',
          'state': state,
          'since': '2026-10-04T12:00:00.000Z',
          'last_event': '2026-10-04T12:00:00.000Z',
          ...?extra,
        };

    test('a live run shows its work and the age of the last event', () {
      final StatusReport r = report(sample('agent'));
      expect(r.dead, isFalse);
      expect(r.text, contains('01-01/green'));
      expect(r.text, contains('last event 1m 30s ago'));
      expect(r.text, isNot(contains('DEAD')));
    });

    test('a sleeping run says until when', () {
      final StatusReport r = report(
        sample(
          'sleeping',
          extra: <String, Object?>{'until': '2026-10-04T13:00:00.000Z'},
        ),
      );
      expect(r.dead, isFalse);
      expect(r.text, contains('sleeping until 2026-10-04T13:00:00.000Z'));
    });

    test('a run whose process is gone is DEAD', () {
      final StatusReport r = report(sample('agent'), alive: false);
      expect(r.dead, isTrue);
      expect(r.text, contains('DEAD'));
    });

    test('a run that ended on purpose is not DEAD', () {
      for (final String state in <String>[
        'halted',
        'finished',
        'interrupted',
      ]) {
        final StatusReport r = report(sample(state), alive: false);
        expect(r.dead, isFalse, reason: state);
        expect(r.text, contains(state));
      }
    });
  });
}
