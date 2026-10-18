import 'dart:io';

import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/config.dart' show Budgets;
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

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

  test('the token budget is 10 × the median, from two chains on', () {
    final dir = Directory.systemTemp.createTempSync('budget');
    addTearDown(() => dir.deleteSync(recursive: true));
    final history = File('${dir.path}/history.jsonl')
      ..writeAsStringSync('{"tokens":1000}\n');
    expect(
      BudgetGuard.tokenBudget(history.path, files: const IoFileStore()),
      isNull,
    );
    history.writeAsStringSync(
      '{"tokens":3000}\n{"tokens":9000}\n',
      mode: FileMode.append,
    );
    expect(
      BudgetGuard.tokenBudget(history.path, files: const IoFileStore()),
      30000,
    );
  });

  group('per-run budgets', () {
    test('every launch carries the run token limit', () async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(runTokens: 1234, phaseTokens: 100000),
      ).run();
      expect(runner.calls.map((s) => s.tokenLimit).toSet(), {1234});
    });

    test('a run over its budget twice halts as a step too big, without '
        'reaching Opus', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(6, false, growable: true);
      final runner = FakeRunner((spec) {
        if (spec.role == 'implementer') {
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'budget_exceeded',
            usage: const Usage(cacheRead: 600),
          );
        }
        return defaultAgent(f, spec);
      });
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
        log: log,
        budgets: const Budgets(runTokens: 500, phaseTokens: 100000),
      ).run();
      expect(code, isNot(0));
      final implementers = runner.calls.where((s) => s.role == 'implementer');
      expect(implementers, hasLength(2));
      expect(implementers.map((s) => s.model), everyElement('sonnet'));
      expect(log.join('\n'), contains('step too big'));
    });

    test('a phase stops launching once its token cap is spent', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(6, false, growable: true);
      final runner = FakeRunner((spec) {
        if (spec.role == 'implementer') {
          return AgentOutcome(
            sessionId: spec.sessionId,
            subtype: 'success',
            structured: const {'status': 'done', 'summary': '', 'notes': ''},
            usage: const Usage(cacheRead: 400),
          );
        }
        return defaultAgent(f, spec);
      });
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
        log: log,
        budgets: const Budgets(runTokens: 500, phaseTokens: 1000),
      ).run();
      expect(code, isNot(0));
      final limits = [
        for (final s in runner.calls)
          if (s.role == 'implementer') s.tokenLimit,
      ];
      expect(limits, [500, 500, 200]);
      expect(log.join('\n'), contains('step too big'));
    });

    test(
      'system_prompt: replace sends the base prompt and the role\'s',
      () async {
        final runner = FakeRunner((spec) => defaultAgent(f, spec));
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
          budgets: const Budgets(systemPrompt: 'replace'),
        ).run();
        final writer = runner.calls.first;
        expect(writer.replaceSystemPrompt, isTrue);
        expect(writer.systemPrompt, contains('headless'));
        expect(writer.systemPrompt, contains('# Role: test-writer'));
      },
    );

    test('a retry after a transient error gets only what is left of the '
        'phase budget', () async {
      var failed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer' && !failed) {
          failed = true;
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'error_during_execution',
            apiErrorStatus: 529,
            usage: const Usage(cacheRead: 400),
            calls: 1,
          );
        }
        return defaultAgent(f, spec);
      });
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(runTokens: 500, phaseTokens: 600),
      ).run();
      final writers = runner.calls.where(
        (s) => s.env['AGENT_KEY'] == '01-01/red',
      );
      expect(writers.map((s) => (s.resume, s.tokenLimit)), [
        (false, 500),
        (true, 200),
      ]);
    });

    test('a session that loaded MCP tools halts the run', () async {
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer') {
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'tool_leak',
          );
        }
        return defaultAgent(f, spec);
      });
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        log: log,
      ).run();
      expect(code, isNot(0));
      expect(runner.calls, hasLength(1));
      expect(log.join('\n'), contains('MCP'));
    });

    test('the ledger records each run\'s context and tool calls', () async {
      final runner = FakeRunner(
        (spec) => AgentOutcome(
          sessionId: spec.sessionId,
          subtype: 'success',
          structured: defaultAgent(f, spec).structured,
          calls: 4,
          firstContext: 9000,
          peakContext: 21000,
          tools: const {'Read': 2},
        ),
      );
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      final first = Ledger(paths.ledger('01')).agentRows.first;
      expect(first.calls, 4);
      expect(first.firstContext, 9000);
      expect(first.peakContext, 21000);
      expect(first.tools, {'Read': 2});
    });
  });

  group('the token budget', () {
    // Each fake agent uses 150 tokens; the budget is 10 × the median.
    void budget(int median) => File(p.join(paths.dir, 'history.jsonl'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{"tokens":$median}\n{"tokens":$median}\n');

    test('lets the agent that crosses it finish its phase and halts before '
        'the next launch', () async {
      budget(30);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      expect(code, 1);
      final phases = [
        for (final c in await chainCommits(f)) '${c.step ?? '-'}/${c.phase}',
      ];
      expect(phases, contains('01-02/red'));
      expect(runner.calls.where((s) => s.role == 'implementer'), hasLength(1));
    });

    test('keeps a finished review when it halts before the skeptic', () async {
      budget(60);
      final runner = FakeRunner((spec) {
        if (spec.role == 'spec-reviewer') {
          return result(spec, {
            'findings': [
              {
                'title': 'off by one',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'convention',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': '',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec, refuteAll: true);
        }
        return defaultAgent(f, spec);
      });
      ChainRun run({bool retry = false}) => chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        retry: retry,
      );
      expect(await run().run(), 1);
      expect(runner.calls.map((s) => s.role), isNot(contains('skeptic')));
      final reviewed = [
        for (final s in runner.calls)
          if (s.role == 'spec-reviewer') s.env['AGENT_KEY'],
      ];
      expect(reviewed, isNotEmpty);
      File(p.join(paths.dir, 'history.jsonl')).deleteSync();
      // The budget lives outside the repository, so only RETRY sees the change.
      runner.calls.clear();
      expect(await run(retry: true).run(), 0);
      expect(runner.calls.map((s) => s.role), contains('skeptic'));
      expect(
        runner.calls.map((s) => s.env['AGENT_KEY']),
        isNot(anyOf([for (final k in reviewed) contains(k)])),
        reason: 'those step reviews finished before the halt',
      );
    });
  });

  group('state files that survive a crash', () {
    const stream =
        '{"type":"assistant","message":{"id":"m1","usage":{"input_tokens":100,'
        '"output_tokens":40,"cache_read_input_tokens":60},"content":[]}}\n'
        '{"type":"assistant","message":{"id":"m2","usage":{"input_tokens":10,'
        '"output_tokens":20},"content":[]}}\n';

    Map<String, Object?> launch(
      String session, {
      String key = '01-01/red',
      String? id,
    }) => {
      'kind': 'launch',
      'key': key,
      'role': 'test-writer',
      'rung': 1,
      'attempt': 1,
      'model': 'sonnet',
      'effort': 'low',
      'session': session,
      'launch': id ?? 'l-$session',
    };

    void transcript(String session, String text) => File(paths.log(session))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);

    ChainRun plain({Budgets budgets = const Budgets(), AgentRunner? runner}) =>
        chainRun(
          f,
          paths,
          runner: runner ?? FakeRunner((spec) => defaultAgent(f, spec)),
          gates: FakeGates(),
          gh: FakeGitHub(),
          budgets: budgets,
        );

    test('a corrupt review state makes the run redo that review', () async {
      final file = File(paths.review('01', 'spec'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"findings": [{"id"');
      expect(await plain().run(), 0);
      expect(
        file.parent.listSync().map((e) => p.basename(e.path)),
        contains(startsWith('chain-01-spec.json.corrupt-')),
      );
      expect(File(paths.review('01', 'spec')).existsSync(), isTrue);
    });

    test('a corrupt disputes file is read as none', () async {
      File(paths.disputes)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"01": ');
      expect(await plain().run(), 0);
    });

    test('a damaged bench file is read as none', () async {
      File(paths.bench('01'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"x"');
      expect(await plain().run(), 0);
    });

    test('a damaged ledger line does not stop the run', () async {
      File(paths.ledger('01'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"kind":"agent","key":"01-01/');
      expect(await plain().run(), 0);
    });

    test('every launch is in the ledger before the agent runs', () async {
      final seen = <bool>[];
      final runner = FakeRunner((spec) {
        seen.add(
          Ledger(paths.ledger('01')).read().any(
            (r) =>
                r['kind'] == 'launch' &&
                r['session'] == spec.sessionId &&
                r['key'] == spec.env['AGENT_KEY'] &&
                r['role'] == spec.role,
          ),
        );
        return defaultAgent(f, spec);
      });
      expect(await plain(runner: runner).run(), 0);
      expect(seen, isNotEmpty);
      expect(seen, everyElement(isTrue));
      final records = Ledger(paths.ledger('01')).read();
      final launches = [
        for (final r in records)
          if (r['kind'] == 'launch') r['launch'],
      ];
      expect(launches.toSet(), hasLength(launches.length));
      expect(
        [
          for (final r in records)
            if (r['kind'] == 'agent') r['launch'],
        ],
        launches,
        reason: 'each agent record names its launch',
      );
    });

    test('a launch with a transcript and no agent record is counted', () {
      final run = plain();
      run.ledger.record(LedgerRow.fromJson(launch('s1')));
      transcript('s1', stream);
      run.reconcileLedger();
      final runs = run.ledger.agentRows.toList();
      expect(runs, hasLength(1));
      expect(runs.single.subtype, 'interrupted');
      expect(runs.single.key, '01-01/red');
      expect(runs.single.role, 'test-writer');
      expect(runs.single.rung, 1);
      expect(runs.single.session, 's1');
      expect(run.ledger.usage.total, 230);
    });

    test('reconciling twice counts a launch once', () {
      final run = plain();
      run.ledger.record(LedgerRow.fromJson(launch('s1')));
      transcript('s1', stream);
      run
        ..reconcileLedger()
        ..reconcileLedger();
      expect(run.ledger.agentRows, hasLength(1));
    });

    test('a launch with an agent record, or no transcript, is left alone', () {
      final run = plain();
      run.ledger
        ..record(LedgerRow.fromJson(launch('s1')))
        ..record(
          LedgerRow.fromJson({
            'kind': 'agent',
            'key': '01-01/red',
            'session': 's1',
            'launch': 'l-s1',
            'usage': const Usage(input: 5).toJson(),
          }),
        )
        ..record(LedgerRow.fromJson(launch('s2')));
      transcript('s1', stream);
      run.reconcileLedger();
      expect(run.ledger.agentRows, hasLength(1));
      expect(run.ledger.usage.total, 5);
    });

    test('a resumed session is charged only what earlier launches did not', () {
      final run = plain();
      run.ledger
        ..record(LedgerRow.fromJson(launch('s1', id: 'first')))
        ..record(
          LedgerRow.fromJson({
            'kind': 'agent',
            'key': '01-01/red',
            'session': 's1',
            'launch': 'first',
            'usage': const Usage(
              input: 100,
              output: 40,
              cacheRead: 60,
            ).toJson(),
          }),
        )
        ..record(LedgerRow.fromJson(launch('s1', id: 'second')));
      transcript('s1', stream);
      run.reconcileLedger();
      final interrupted = run.ledger.agentRows.last;
      expect(interrupted.subtype, 'interrupted');
      expect(interrupted.usage.total, 30);
    });

    test('the interrupted tokens count against the phase budget', () async {
      final run = plain(budgets: const Budgets(phaseTokens: 200));
      run.ledger.record(LedgerRow.fromJson(launch('s1')));
      transcript('s1', stream);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await plain(
        budgets: const Budgets(phaseTokens: 200),
        runner: runner,
      ).run();
      expect(code, 1);
      expect(runner.calls, isEmpty, reason: 'the phase had spent its budget');
      expect(Ledger(paths.ledger('01')).usage.total, 230);
    });

    test('an interrupted run is not an overrun', () async {
      final run = plain(budgets: const Budgets(overruns: 1));
      run.ledger.record(LedgerRow.fromJson(launch('s1')));
      transcript('s1', stream);
      expect(
        await plain(budgets: const Budgets(overruns: 1)).run(),
        0,
        reason: 'only budget_exceeded runs count toward step too big',
      );
    });

    test('a killed agent is counted by the next run', () async {
      var killed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer' && !killed) {
          killed = true;
          transcript(spec.sessionId, stream);
          throw const ProcessException('claude', [], 'killed');
        }
        return defaultAgent(f, spec);
      });
      expect(await plain(runner: runner).run(), 3);
      expect(Ledger(paths.ledger('01')).agentRows, isEmpty);
      expect(await plain(runner: runner).run(), 0);
      final interrupted = Ledger(paths.ledger('01')).agentRows
          .where((r) => r.subtype == 'interrupted');
      expect(interrupted, hasLength(1));
    });
  });
}
