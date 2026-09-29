import 'dart:io';

import 'package:agentctl/src/commands/bench.dart';
import 'package:agentctl/src/commands/plan_check.dart';
import 'package:agentctl/src/commands/snap.dart';
import 'package:agentctl/src/diff_coverage.dart';
import 'package:agentctl/src/orchestrator/agent_settings.dart';
import 'package:agentctl/src/orchestrator/briefs.dart';
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/entry.dart';
import 'package:agentctl/src/orchestrator/feature.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/pr_body.dart';
import 'package:agentctl/src/orchestrator/roles.dart';
import 'package:agentctl/src/orchestrator/run_chain.dart';
import 'package:agentctl/src/orchestrator/trailers.dart';
import 'package:agentctl/src/spec.dart';
import 'package:test/test.dart';

import '_fixture.dart';

void main() {
  group('trailers', () {
    test('render in key order and parse back', () {
      final text = renderTrailers({
        'Phase': 'green',
        'Topic': 't',
        'Step': '01-02',
        'Rung': '3',
        'Goal': '',
      });
      expect(
        text,
        'Agent-Topic: t\nAgent-Step: 01-02\nAgent-Phase: green\nAgent-Rung: 3',
      );
      expect(parseTrailers('subject\n\nbody\n\n$text'), {
        'Topic': 't',
        'Step': '01-02',
        'Phase': 'green',
        'Rung': '3',
      });
    });

    test('parseLog splits records', () {
      final log =
          'abc\x1fs1\x1fs1\n\nAgent-Phase: red\x1e\n'
          'def\x1fs2\x1fs2\n\nAgent-Phase: green\nAgent-Step: 01-01\x1e';
      final commits = parseLog(log);
      expect(commits.map((c) => (c.sha, c.phase, c.step)), [
        ('abc', 'red', null),
        ('def', 'green', '01-01'),
      ]);
    });
  });

  group('diff coverage parsing', () {
    test('addedLineNumbers reads -U0 hunks per new-side file', () {
      const diff = '''
diff --git a/packages/x/lib/a.dart b/packages/x/lib/a.dart
--- a/packages/x/lib/a.dart
+++ b/packages/x/lib/a.dart
@@ -3,0 +4,2 @@ class A {
+  int a() => 1;
+  int b() => 2;
@@ -10 +12 @@
+  x
@@ -20,3 +23,0 @@
diff --git a/packages/x/lib/gone.dart b/packages/x/lib/gone.dart
--- a/packages/x/lib/gone.dart
+++ /dev/null
@@ -1,2 +0,0 @@
''';
      expect(addedLineNumbers(diff), {
        'packages/x/lib/a.dart': {4, 5, 12},
      });
    });

    test('parseLcov maps executable lines to hits', () {
      const lcov =
          'SF:lib/a.dart\nDA:4,1\nDA:5,0\nend_of_record\nSF:lib/b.dart\nDA:1,3\nend_of_record\n';
      expect(parseLcov(lcov), {
        'lib/a.dart': {4: 1, 5: 0},
        'lib/b.dart': {1: 3},
      });
    });

    test('lineRanges and looksExecutable', () {
      expect(lineRanges([1, 2, 3, 7, 9, 10]), '1-3, 7, 9-10');
      expect(looksExecutable('  return x + 1;'), isTrue);
      for (final line in [
        '',
        '  // c',
        "import 'x.dart';",
        '  }',
        '@override',
      ]) {
        expect(looksExecutable(line), isFalse, reason: line);
      }
    });
  });

  group('stream parser', () {
    test('reads the result, a rejected rate limit and tool summaries', () {
      final events = <String>[];
      final p = StreamParser('sid', onEvent: events.add)
        ..add('{"type":"system","subtype":"init"}')
        ..add(
          '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Edit","input":{"file_path":"packages/x/lib/a.dart"}}]}}',
        )
        ..add(
          '{"type":"rate_limit_event","rate_limit_info":{"status":"rejected","resetsAt":1790585400}}',
        )
        ..add(
          '{"type":"result","subtype":"success","is_error":false,"session_id":"sid","num_turns":4,"total_cost_usd":0.5,'
          '"usage":{"input_tokens":10,"output_tokens":20,"cache_read_input_tokens":300,"cache_creation_input_tokens":40},'
          '"structured_output":{"status":"done"},"result":"ok"}',
        );
      final o = p.outcome(0);
      expect(events, ['Edit packages/x/lib/a.dart']);
      expect(o.status, 'done');
      expect(o.usage.total, 370);
      expect(o.turns, 4);
      expect(
        o.rateLimitedUntil,
        DateTime.fromMillisecondsSinceEpoch(1790585400 * 1000),
      );
    });

    test(
      'an allowed rate-limit event is not a limit; no result is a crash',
      () {
        final p = StreamParser('sid')
          ..add(
            '{"type":"rate_limit_event","rate_limit_info":{"status":"allowed","resetsAt":1}}',
          );
        final o = p.outcome(1);
        expect(o.rateLimitedUntil, isNull);
        expect(o.subtype, 'crash');
        expect(o.isError, isTrue);
      },
    );

    test('resumed specs keep the role and switch to --resume', () {
      const spec = AgentSpec(
        role: 'implementer',
        model: 'sonnet',
        effort: 'low',
        maxTurns: 10,
        sessionId: 'sid',
        prompt: 'go',
        systemPrompt: 'sys',
        settingsFile: '/s.json',
        tools: ['Read'],
      );
      expect(
        spec.args(),
        containsAll(['--session-id', 'sid', '--tools', 'Read']),
      );
      final r = spec.resumed('continue').args();
      expect(
        r,
        containsAll([
          '--resume',
          'sid',
          '--model',
          'sonnet',
          '--effort',
          'low',
        ]),
      );
      expect(r, isNot(contains('--session-id')));
    });
  });

  group('agent settings', () {
    const layout = SandboxLayout(
      worktree: '/w/frontend-wk-t',
      gitCommonDir: '/w/.git/modules/frontend',
      sdk: '/sdk',
      home: '/h',
      hostSockets: ['/run/user/1000', '/run/dbus', '/run/docker.sock'],
    );

    test('writers get cache holes; protected paths are write-denied twice', () {
      final s = agentSettings(layout, role('implementer'));
      final sandbox = s['sandbox']! as Map<String, Object?>;
      final fs = sandbox['filesystem']! as Map<String, Object?>;
      expect(fs['allowWrite'], contains('/sdk'));
      expect(
        fs['denyRead'],
        containsAll(['~/', '/run/user/1000', '/run/dbus', '/run/docker.sock']),
      );
      expect(fs['denyWrite'], contains('/w/frontend-wk-t/tool'));
      expect(sandbox['allowUnsandboxedCommands'], isFalse);
      final perms = s['permissions']! as Map<String, Object?>;
      expect(perms['allow'], contains('Edit(//w/frontend-wk-t/**)'));
      expect(perms['deny'], contains('Edit(//w/frontend-wk-t/tool/**)'));
      final hooks = s['hooks']! as Map<String, Object?>;
      expect(
        hooks.keys,
        containsAll(['SessionStart', 'PreToolUse', 'PostToolUse']),
      );
    });

    test('read-only roles cannot write the worktree and get no edit hooks', () {
      final s = agentSettings(layout, role('skeptic'));
      final fs =
          ((s['sandbox']! as Map)['filesystem']! as Map<String, Object?>);
      expect(fs['allowWrite'], isEmpty);
      expect(fs['denyWrite'], contains('/w/frontend-wk-t'));
      expect((s['hooks']! as Map).containsKey('PostToolUse'), isFalse);
      expect(
        ((s['permissions']! as Map)['allow']! as List).any(
          (r) => '$r'.startsWith('Edit'),
        ),
        isFalse,
      );
    });

    Object? unixSockets(SandboxLayout l) =>
        ((agentSettings(l, role('implementer'))['sandbox']! as Map)['network']!
            as Map)['allowAllUnixSockets'];

    test('Unix sockets stay blocked unless the AppArmor workaround is on', () {
      expect(unixSockets(layout), isFalse);
      const ubuntu = SandboxLayout(
        worktree: '/w/frontend-wk-t',
        gitCommonDir: '/w/.git/modules/frontend',
        sdk: '/sdk',
        home: '/h',
        allowAllUnixSockets: true,
      );
      expect(unixSockets(ubuntu), isTrue);
    });

    test('the workaround follows the AppArmor userns restriction', () {
      expect(needsUnixSocketWorkaround('1\n'), isTrue);
      expect(needsUnixSocketWorkaround('0\n'), isFalse);
      expect(needsUnixSocketWorkaround(null), isFalse);
    });

    test(
      'host socket candidates cover containers, multiplexers and agents',
      () {
        final c = hostSocketCandidates(1000, ['ssh-XyZ', 'other', 'tmux-1000']);
        expect(
          c,
          containsAll([
            '/run/user/1000',
            '/run/dbus',
            '/tmp/.X11-unix',
            '/run/docker.sock',
            '/run/podman',
            '/tmp/tmux-1000',
            '/tmp/ssh-XyZ',
          ]),
        );
        expect(c, isNot(contains('/tmp/other')));
      },
    );
  });

  group('host portability', () {
    test('flutterRoot is read from --version --machine, past any banner', () {
      expect(
        flutterRootFrom(
          'Waiting for another flutter command…\n'
          '{\n  "frameworkVersion": "3.47.5",\n'
          '  "flutterRoot": "/opt/sdk"\n}\n',
        ),
        '/opt/sdk',
      );
      expect(flutterRootFrom('no json here'), isNull);
    });

    test('an SDK needs bin/flutter and a writable bin/cache/dart-sdk', () {
      final root = Directory.systemTemp.createTempSync('sdk');
      addTearDown(() => root.deleteSync(recursive: true));
      expect(flutterSdkProblem(root.path), contains('bin/flutter'));
      File('${root.path}/bin/flutter').createSync(recursive: true);
      expect(flutterSdkProblem(root.path), contains('dart-sdk'));
      Directory('${root.path}/bin/cache/dart-sdk').createSync(recursive: true);
      expect(flutterSdkProblem(root.path), isNull);
    });

    test('tools the sandboxes run must be on the fixed system PATH', () {
      final present = {'/usr/bin/bash', '/usr/bin/git'};
      expect(toolsOffSandboxPath(present.contains), ['just']);
      expect(toolsOffSandboxPath((p) => true), isEmpty);
    });

    test('socat is a required tool (the agent sandbox needs it)', () {
      expect(requiredTools, contains('socat'));
    });
  });

  group('dummy env', () {
    const envDart = '''
  @EnviedField(varName: 'API_URL')
  static const String apiUrl = _Env.apiUrl;
  @EnviedField(varName: 'POSTHOG_API_KEY')
  static const String posthogApiKey = _Env.posthogApiKey;
  @EnviedField(varName: 'POSTHOG_DEBUG', defaultValue: false)
  static const bool posthogDebug = _Env.posthogDebug;
  @EnviedField(varName: 'MAX_REDIRECTS', defaultValue: 5)
  static const int maxRedirects = _Env.maxRedirects;
''';
    const example =
        '# comment\nAPI_URL=...\nPOSTHOG_API_KEY=...\n'
        'POSTHOG_DEBUG=...\nMAX_REDIRECTS=3\n';

    test('keeps valid values, fakes URLs and keys, drops the rest', () {
      final env = dummyEnv(example, envDart);
      expect(env, contains('# comment'));
      expect(env, contains('API_URL=https://example.invalid'));
      expect(env, contains('POSTHOG_API_KEY=dummy'));
      expect(env, contains('MAX_REDIRECTS=3'));
      expect(env, isNot(contains('POSTHOG_DEBUG')));
    });

    test(
      'writeDummyEnv creates .env.dev once and never overwrites it',
      () async {
        final f = await Fixture.create();
        addTearDown(f.dispose);
        expect(writeDummyEnv(f.ws), isFalse, reason: 'no .env.example yet');

        f.write('$envDir/.env.example', example);
        f.write('packages/core/lib/src/config/env/env.dart', envDart);
        expect(writeDummyEnv(f.ws), isTrue);
        expect(f.ws.read('$envDir/.env.dev'), contains('example.invalid'));

        f.write('$envDir/.env.dev', 'API_URL=https://real\n');
        expect(writeDummyEnv(f.ws), isFalse);
        expect(f.ws.read('$envDir/.env.dev'), 'API_URL=https://real\n');
      },
    );
  });

  group('briefs', () {
    test('pull the cited Decisions and acceptance examples', () {
      const plan =
          '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | a | x |\n| **D2** | b | y |\n| D3 | c | z |\n';
      expect(decisionRows(plan, ['D2', 'D3']), contains('| **D2** | b | y |'));
      expect(decisionRows(plan, ['D2', 'D3']), isNot(contains('| D1 |')));
      const req = '- **A1** — Given one\n- **A2** — Given two\n';
      expect(
        acceptanceLines(req, citedExamples('case "x (A2)"')),
        '- **A2** — Given two',
      );
    });
  });

  group('goals in plans', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    test('plans without goals stay valid; one goal makes them required', () {
      expect(planIssues(f.ws, Plan.load(f.ws, 'topic')), isEmpty);
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', extra: 'goal: G1\n'),
      );
      final issues = planIssues(f.ws, Plan.load(f.ws, 'topic')).join('\n');
      expect(issues, contains('01-02-b.md: goal is missing'));
      expect(issues, contains('no "## Goals" table'));
    });

    test('goals must be contiguous and forbid patterns must compile', () {
      f.write(
        'docs/specs/topic/plan.md',
        '${f.ws.read('docs/specs/topic/plan.md')}\n## Goals\n',
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', extra: 'goal: G1\nforbid: ["(unclosed"]\n'),
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        stepFile(id: '01-02', extra: 'goal: G2\n'),
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-03-c.md',
        stepFile(id: '01-03', extra: 'goal: G1\n'),
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        stepFile(id: '01-02', redOk: true, extra: 'goal: G2\n'),
      );
      final plan = Plan.load(f.ws, 'topic');
      final issues = planIssues(f.ws, plan).join('\n');
      expect(issues, contains('goal G1 is not contiguous'));
      expect(issues, contains('does not compile'));
      expect(plan.chain(1).goals.map((g) => g.$1), ['G1', 'G2', 'G1']);
    });
  });

  group('goldens and benchmarks', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    test('plan-check requires goldens and bench files in their places', () {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(
          id: '01-01',
          extra:
              'goldens: [packages/demo/test/tile_golden_test.dart, '
              'packages/demo/test/goldens/tile_test.dart]\n'
              'bench: [packages/demo/benchmark/sort_benchmark.dart]\n',
        ),
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        stepFile(
          id: '01-02',
          tdd: 'none',
          extra: 'goldens: [packages/demo/test/goldens/a_golden_test.dart]\n',
        ),
      );
      final issues = planIssues(f.ws, Plan.load(f.ws, 'topic')).join('\n');
      expect(
        issues,
        contains(
          "tile_golden_test.dart is not under a listed package's test/goldens/",
        ),
      );
      expect(issues, contains('tile_test.dart is not *_golden_test.dart'));
      expect(issues, isNot(contains('sort_benchmark.dart')));
      expect(issues, contains('a tdd: none step cannot declare goldens'));
    });

    test('a golden test owns one PNG per environment per fileName', () {
      f.write(
        'packages/demo/test/goldens/w/tiles_golden_test.dart',
        "goldenTest('a', fileName: 'tile', builder: b);\n"
            'goldenTest("b", fileName: "tile_dark", builder: b);\n',
      );
      expect(
        goldenImagesOf(
          f.ws,
          'packages/demo/test/goldens/w/tiles_golden_test.dart',
        ),
        {
          'packages/demo/test/goldens/w/linux/tile.png',
          'packages/demo/test/goldens/w/ci/tile.png',
          'packages/demo/test/goldens/w/linux/tile_dark.png',
          'packages/demo/test/goldens/w/ci/tile_dark.png',
        },
      );
      expect(isGoldenImage('packages/demo/test/goldens/w/ci/tile.png'), isTrue);
      expect(isGoldenImage('packages/demo/assets/logo.png'), isFalse);
      expect(
        isGoldenImage(
          'packages/demo/test/goldens/w/failures/tile_testImage.png',
        ),
        isFalse,
      );
    });

    test('bench reads BENCH print events and reports against a baseline', () {
      final stdout = [
        '{"type":"print","message":"BENCH {\\"name\\":\\"sort\\",\\"us\\":120.5}"}',
        '{"type":"print","message":"unrelated"}',
        'not json',
      ].join('\n');
      expect(parseBenchmarks(stdout), {'sort': 120.5});
      final report = benchReport({
        'rows': [
          {
            'package': 'packages/demo',
            'name': 'sort',
            'baseline_us': 100,
            'us': 120.5,
            'delta_percent': 21,
          },
          {'package': 'packages/demo', 'name': 'new', 'us': 3},
        ],
        'failed': ['packages/other'],
      });
      expect(
        report,
        contains('| packages/demo | sort | 100.0 | 120.5 | 21 % |'),
      );
      expect(report, contains('| new | — | 3.0 | new |'));
      expect(report, contains('failed to run in: packages/other'));
      expect(benchReport(null), contains('not run yet'));
    });
  });

  group('chain helpers', () {
    test('feature issue number and chain issue titles', () {
      expect(
        featureIssueNumber('| **GitHub issue** | [#42](https://x/42) |'),
        42,
      );
      expect(featureIssueNumber('| **GitHub issue** | _none_ |'), isNull);
      expect(
        chainIssueTitle('t', '02', 'Home deck'),
        '[t] Chain 02: Home deck',
      );
      expect(ChainRun.tokenBudget('/nonexistent/history.jsonl'), isNull);
    });
  });

  group('vault paths', () {
    test('specs, lessons and protected paths live under docs/', () {
      expect(Plan.dirOf('x'), 'docs/specs/x');
      expect(lessonsPath('planner'), 'docs/lessons/planner.md');
      expect(protectedPaths, contains('docs'));
      expect(
        protectedPaths,
        isNot(anyOf(contains('specs'), contains('agent_docs'))),
      );
    });
  });
}
