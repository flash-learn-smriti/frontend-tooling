import 'dart:io';

import 'package:agentctl/src/commands/bench.dart';
import 'package:agentctl/src/commands/plan_check.dart';
import 'package:agentctl/src/commands/red.dart';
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

    test('a compaction is reported', () {
      final events = <String>[];
      StreamParser('sid', onEvent: events.add).add(
        '{"type":"system","subtype":"compact_boundary","compact_metadata":{"trigger":"auto","pre_tokens":170000}}',
      );
      expect(events, ['context compacted (auto, 170000 tokens)']);
    });

    test('agents never inherit a switch that disables auto-compaction', () {
      final env = ClaudeCli.agentEnv(
        {'PATH': '/bin', 'DISABLE_AUTO_COMPACT': '1', 'XDG_RUNTIME_DIR': '/r'},
        {'DISABLE_COMPACT': '1', 'AGENT_ROLE': 'fixer'},
      );
      expect(env, {'PATH': '/bin', 'AGENT_ROLE': 'fixer'});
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

  group('red verdict', () {
    List<String> verdict({
      String tdd = 'characterize',
      List<String> missing = const [],
      List<String> failing = const [],
      List<String> libChanges = const [],
      bool stubsDeclared = false,
      int stubs = 0,
    }) => redProblems(
      tdd: tdd,
      fix: false,
      missing: missing,
      failing: failing,
      libChanges: libChanges,
      stubsDeclared: stubsDeclared,
      stubs: stubs,
    );

    test('characterize red passes when every case exists and passes (A47)', () {
      expect(verdict(), isEmpty);
    });

    test('characterize red fails naming each failing case (A48)', () {
      final problems = verdict(
        failing: [
          'test/a_test.dart: "round trips"',
          'test/a_test.dart: "bounds"',
        ],
      );
      expect(problems, hasLength(1));
      expect(
        problems.single,
        startsWith('characterize: 2 planned case(s) fail:'),
      );
      expect(problems.single, contains('test/a_test.dart: "round trips"'));
      expect(problems.single, contains('test/a_test.dart: "bounds"'));
    });

    test('characterize red fails naming a changed lib file (A49)', () {
      expect(verdict(libChanges: ['packages/core/lib/src/a.dart']), [
        'characterize: lib file(s) changed: packages/core/lib/src/a.dart',
      ]);
    });

    test('strict red still fails when no planned case fails', () {
      expect(verdict(tdd: 'strict'), [
        'no planned case fails — nothing is pinned by these tests',
      ]);
      expect(
        verdict(tdd: 'strict', failing: ['test/a_test.dart: "x"']),
        isEmpty,
      );
    });

    Step stepWithStubs(String stubs) => Step.parse(
      'docs/specs/t/chains/01-a/01-01-a.md',
      '---\nid: 01-01\ntdd: behaviour\nstubs: |\n$stubs---\n',
    );

    test('stubs expect the tdd-stub marker by default', () {
      expect(stepWithStubs('  int answer();\n').stubsThrow, isTrue);
    });

    test('a signature-only stubs block skips the tdd-stub marker check', () {
      final step = stepWithStubs(
        '  // signature change only; not a tdd-stub\n  void f({required int a});\n',
      );
      expect(step.stubsThrow, isFalse);
    });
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

  group('briefs with linked notes', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    const stepPath = 'docs/specs/topic/chains/01-first/01-01-a.md';

    void note(String name, String body, {bool frontmatter = true}) => f.write(
      'docs/specs/topic/notes/$name.md',
      frontmatter ? '---\ntags:\n  - spec-note\n---\n$body\n' : '$body\n',
    );

    String brief(String stepBody) {
      f.write(stepPath, '${stepFile(id: '01-01')}\n$stepBody\n');
      final plan = Plan.load(f.ws, 'topic');
      return stepContext(f.ws, plan, plan.step('01-01'), role('implementer'));
    }

    test('the brief inlines each linked note once, in first-appearance '
        'order (A4)', () {
      note('alpha', 'ALPHA-BODY');
      note('beta', 'BETA-BODY');
      final text = brief(
        '[[specs/topic/notes/beta|Beta]] [[specs/topic/notes/alpha]] '
        '[[specs/topic/notes/beta#Heading]] [[specs/topic/notes/alpha\\|x]]',
      );
      expect(text, contains('Linked notes'));
      expect('BETA-BODY'.allMatches(text), hasLength(1));
      expect('ALPHA-BODY'.allMatches(text), hasLength(1));
      expect(text.indexOf('BETA-BODY'), lessThan(text.indexOf('ALPHA-BODY')));
    });

    test('the brief does not inline guide or other vault links (A4)', () {
      f.write('docs/guides/testing.md', 'GUIDE-BODY\n');
      note('alpha', 'ALPHA-BODY');
      final text = brief(
        '[[testing]] [[guides/testing]] [[specs/other/notes/alpha]] '
        '[[specs/topic/plan|plan]]',
      );
      expect(text, isNot(contains('GUIDE-BODY')));
      expect(text, isNot(contains('ALPHA-BODY')));
      expect(text, isNot(contains('Linked notes')));
    });

    test('a note linked only from another note is not inlined (A5)', () {
      note('alpha', 'ALPHA-BODY see [[specs/topic/notes/beta]]');
      note('beta', 'BETA-BODY');
      final text = brief('[[specs/topic/notes/alpha]]');
      expect(text, contains('ALPHA-BODY'));
      expect(text, isNot(contains('BETA-BODY')));
    });

    test('an inlined note has its frontmatter stripped', () {
      note('alpha', 'ALPHA-BODY');
      final text = brief('[[specs/topic/notes/alpha]]');
      expect(text, contains('### alpha'));
      expect(text, contains('ALPHA-BODY'));
      expect(text, isNot(contains('spec-note')));
    });

    test('a link to a note that does not exist is not inlined', () {
      final text = brief('[[specs/topic/notes/missing]]');
      expect(text, isNot(contains('### missing')));
      expect(text, isNot(contains('Linked notes')));
    });

    test('an acceptance example keeps its continuation lines and stops '
        'before the next (A6)', () {
      const req =
          '- **A1** — Given one\n'
          '  and more of one\n'
          '  - nested is a new item\n'
          '- **A2** — Given two\n'
          '  continues here\n'
          '  and here\n'
          '\n'
          'after the blank line\n'
          '- **A3** — Given three\n'
          '## Heading\n';
      expect(
        acceptanceLines(req, {'A2'}),
        '- **A2** — Given two\n  continues here\n  and here',
      );
      expect(
        acceptanceLines(req, {'A1', 'A3'}),
        '- **A1** — Given one\n  and more of one\n- **A3** — Given three',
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

    test('plan-check keeps declared goldens out of an agent step verify', () {
      String step(String id, String verify, {String runner = ''}) => stepFile(
        id: id,
        extra:
            '${runner}goldens: [packages/demo/test/goldens/a_golden_test.dart]\n',
      ).replaceFirst('verify: ["true"]', 'verify: $verify');
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        step('01-01', '["cd packages/demo && flutter test --no-pub"]'),
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        step(
          '01-02',
          '["cd packages/demo && flutter test --no-pub --exclude-tags golden", '
              '"cd packages/demo && flutter test --no-pub -x golden", '
              '"cd packages/demo && flutter test --no-pub test/src", '
              '"cd packages/demo && flutter test test/goldens"]',
        ),
      );
      var issues = planIssues(f.ws, Plan.load(f.ws, 'topic')).join('\n');
      expect(
        issues,
        contains(
          '01-01-a.md: verify "cd packages/demo && flutter test --no-pub" '
          'runs the declared goldens',
        ),
      );
      expect(
        RegExp('01-02-b.md: verify').allMatches(issues).map((m) => m[0]),
        hasLength(1),
      );
      expect(
        issues,
        contains('"cd packages/demo && flutter test test/goldens"'),
      );

      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        step(
          '01-01',
          '["cd packages/demo && flutter test --no-pub"]',
          runner: 'runner: human\n',
        ),
      );
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        step(
          '01-02',
          '["cd packages/demo && flutter test --no-pub"]',
          runner: 'runner: human\n',
        ),
      );
      issues = planIssues(f.ws, Plan.load(f.ws, 'topic')).join('\n');
      expect(issues, isNot(contains('runs the declared goldens')));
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

    test('the token budget is 10 × the median, from two chains on', () {
      final dir = Directory.systemTemp.createTempSync('budget');
      addTearDown(() => dir.deleteSync(recursive: true));
      final history = File('${dir.path}/history.jsonl')
        ..writeAsStringSync('{"tokens":1000}\n');
      expect(ChainRun.tokenBudget(history.path), isNull);
      history.writeAsStringSync(
        '{"tokens":3000}\n{"tokens":9000}\n',
        mode: FileMode.append,
      );
      expect(ChainRun.tokenBudget(history.path), 30000);
    });

    test('a newer pubspec of any workspace member makes deps stale', () async {
      final f = await Fixture.create();
      addTearDown(f.dispose);
      f.write('pubspec.yaml', 'name: root\nworkspace:\n  - tool/agentctl\n');
      f.write('tool/agentctl/pubspec.yaml', 'name: agentctl\n');
      final config = File(f.ws.abs('.dart_tool/package_config.json'))
        ..createSync(recursive: true)
        ..writeAsStringSync('{}');
      final lock = File(f.ws.abs('pubspec.lock'))..writeAsStringSync('');
      final past = DateTime.now().subtract(const Duration(minutes: 1));
      config.setLastModifiedSync(past);
      lock.setLastModifiedSync(past);
      for (final spec in [
        'pubspec.yaml',
        'packages/demo/pubspec.yaml',
        'apps/smriti/pubspec.yaml',
      ]) {
        File(f.ws.abs(spec)).setLastModifiedSync(past);
      }
      expect(dependenciesStale(f.ws), isTrue);
      markResolved(f.ws);
      expect(dependenciesStale(f.ws), isFalse);
      expect(
        lock.lastModifiedSync().isBefore(
          File(f.ws.abs('tool/agentctl/pubspec.yaml')).lastModifiedSync(),
        ),
        isFalse,
        reason: 'dart run re-resolves while a pubspec is newer than the lock',
      );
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
