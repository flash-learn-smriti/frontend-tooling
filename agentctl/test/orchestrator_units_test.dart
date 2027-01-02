import 'dart:io';

import 'package:agentctl/src/agents/data/claude_cli.dart';
import 'package:agentctl/src/agents/domain/agent_settings.dart';
import 'package:agentctl/src/agents/domain/brief_fragments.dart';
import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/lessons_file.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/step_brief.dart';
import 'package:agentctl/src/agents/domain/stream_parser.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/package_paths.dart';
import 'package:agentctl/src/chain/domain/pr_body.dart';
import 'package:agentctl/src/chain/domain/run_env.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart';
import 'package:agentctl/src/feature/domain/tls_dir.dart';
import 'package:agentctl/src/feature/presentation/local_env_files.dart';
import 'package:agentctl/src/gates/domain/bench_results.dart';
import 'package:agentctl/src/gates/domain/deps.dart';
import 'package:agentctl/src/gates/domain/diff_coverage.dart';
import 'package:agentctl/src/gates/domain/gate_tooling.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/gates/domain/golden_images.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/red_gate.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:fpdart/fpdart.dart' show None, Some;
import 'package:test/test.dart';

import '_fixture.dart';

const List<String> _secretCliDenies = <String>[
  'Bash(secretspec get:*)',
  'Bash(secretspec export:*)',
  'Bash(secretspec run:*)',
  'Bash(secretspec import:*)',
  'Bash(bw:*)',
  'Bash(bws:*)',
  'Bash(secret-tool:*)',
  'Bash(security:*)',
];

// lint-allow: smriti/test-mirror — unit checks spanning the agents, gates and workspace modules, not one source file
void main() {
  group('trailers', () {
    test('render in key order and parse back', () {
      final String text = renderTrailers(<String, String>{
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
      expect(parseTrailers('subject\n\nbody\n\n$text'), <String, String>{
        'Topic': 't',
        'Step': '01-02',
        'Phase': 'green',
        'Rung': '3',
      });
    });

    test('parseLog splits records', () {
      const String log =
          'abc\x1fs1\x1fs1\n\nAgent-Phase: red\x1e\n'
          'def\x1fs2\x1fs2\n\nAgent-Phase: green\nAgent-Step: 01-01\x1e';
      final List<TrailerCommit> commits = parseLog(log);
      expect(
        commits.map((TrailerCommit c) => (c.sha, c.phase, c.step)),
        <(String, String, String?)>[
          ('abc', 'red', null),
          ('def', 'green', '01-01'),
        ],
      );
    });

    test('parseLog still reads a goal commit of a format-1 chain', () {
      final List<TrailerCommit> commits = parseLog(
        'abc\x1fs1\x1fs1\n\nAgent-Chain: 01\nAgent-Goal: G1\n'
        'Agent-Phase: goal\x1e',
      );
      expect(commits.single.phase, 'goal');
      expect(commits.single.trailers['Goal'], 'G1');
    });
  });

  group('diff coverage parsing', () {
    test('addedLineNumbers reads -U0 hunks per new-side file', () {
      const String diff = '''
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
      expect(addedLineNumbers(diff), <String, Set<int>>{
        'packages/x/lib/a.dart': <int>{4, 5, 12},
      });
    });

    test('parseLcov maps executable lines to hits', () {
      const String lcov =
          'SF:lib/a.dart\nDA:4,1\nDA:5,0\nend_of_record\nSF:lib/b.dart\nDA:1,3\nend_of_record\n';
      expect(parseLcov(lcov), <String, Map<int, int>>{
        'lib/a.dart': <int, int>{4: 1, 5: 0},
        'lib/b.dart': <int, int>{1: 3},
      });
    });

    test('lineRanges and looksExecutable', () {
      expect(lineRanges(<int>[1, 2, 3, 7, 9, 10]), '1-3, 7, 9-10');
      expect(looksExecutable('  return x + 1;'), isTrue);
      for (final String line in <String>[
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
      final List<String> events = <String>[];
      final StreamParser p = StreamParser('sid', onEvent: events.add)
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
      final AgentOutcome o = p.outcome(0);
      expect(events, <String>['Edit packages/x/lib/a.dart']);
      expect(o.status, 'done');
      expect(o.usage.total, 370);
      expect(o.turns, 4);
      expect(
        o.rateLimitedUntil,
        DateTime.fromMillisecondsSinceEpoch(1790585400 * 1000),
      );
    });

    test('a compaction is reported', () {
      final List<String> events = <String>[];
      StreamParser('sid', onEvent: events.add).add(
        '{"type":"system","subtype":"compact_boundary","compact_metadata":{"trigger":"auto","pre_tokens":170000}}',
      );
      expect(events, <String>['context compacted (auto, 170000 tokens)']);
    });

    test('agents never inherit a switch that disables auto-compaction', () {
      final Map<String, String> env = ClaudeCli.agentEnv(
        <String, String>{
          'PATH': '/bin',
          'DISABLE_AUTO_COMPACT': '1',
          'XDG_RUNTIME_DIR': '/r',
        },
        <String, String>{'DISABLE_COMPACT': '1', 'AGENT_ROLE': 'fixer'},
      );
      expect(env, <String, String>{
        'PATH': '/bin',
        'AGENT_ROLE': 'fixer',
        'FLUTTER_SUPPRESS_ANALYTICS': 'true',
        'DO_NOT_TRACK': '1',
      });
    });

    test(
      'an allowed rate-limit event is not a limit; no result is a crash',
      () {
        final StreamParser p = StreamParser('sid')
          ..add(
            '{"type":"rate_limit_event","rate_limit_info":{"status":"allowed","resetsAt":1}}',
          );
        final AgentOutcome o = p.outcome(1);
        expect(o.rateLimitedUntil, isNull);
        expect(o.subtype, 'crash');
        expect(o.isError, isTrue);
      },
    );

    test('resumed specs keep the role and switch to --resume', () {
      const AgentSpec spec = AgentSpec(
        role: 'implementer',
        model: 'sonnet',
        effort: 'low',
        maxTurns: 10,
        sessionId: 'sid',
        prompt: 'go',
        systemPrompt: 'sys',
        settingsFile: '/s.json',
        tools: <String>['Read'],
      );
      expect(
        spec.args(),
        orderedEquals(<dynamic>[
          '-p',
          'go',
          '--output-format',
          'stream-json',
          '--verbose',
          '--model',
          'sonnet',
          '--effort',
          'low',
          '--max-turns',
          '10',
          '--permission-mode',
          'dontAsk',
          '--setting-sources',
          'project',
          '--strict-mcp-config',
          '--settings',
          '/s.json',
          '--append-system-prompt',
          'sys',
          '--session-id',
          'sid',
          '--tools',
          'Read',
        ]),
      );
      final List<String> r = spec.resumed('continue').args();
      expect(
        r,
        orderedEquals(<dynamic>[
          '-p',
          'continue',
          '--output-format',
          'stream-json',
          '--verbose',
          '--model',
          'sonnet',
          '--effort',
          'low',
          '--max-turns',
          '10',
          '--permission-mode',
          'dontAsk',
          '--setting-sources',
          'project',
          '--strict-mcp-config',
          '--settings',
          '/s.json',
          '--append-system-prompt',
          'sys',
          '--resume',
          'sid',
          '--tools',
          'Read',
        ]),
      );
      expect(r, isNot(contains('--session-id')));
    });

    String call(String id, int read, int write, [String block = 'text']) =>
        '{"type":"assistant","message":{"id":"$id","content":[{"type":"$block","name":"Bash","input":{}}],'
        '"usage":{"input_tokens":1,"output_tokens":2,"cache_read_input_tokens":$read,"cache_creation_input_tokens":$write}}}';

    test("usage is counted once per API call, with the run's shape", () {
      final StreamParser p = StreamParser('sid')
        ..add('{"type":"system","subtype":"init","tools":["Bash","Read"]}')
        ..add(call('m1', 0, 10000, 'thinking'))
        ..add(call('m1', 0, 10000, 'tool_use'))
        ..add(call('m2', 10000, 500, 'tool_use'))
        ..add(call('m3', 10500, 2000));
      expect(p.calls, 3);
      expect(p.streamed.total, 3 * 3 + 10000 + 10500 + 12500);
      expect(p.firstContext, 10001);
      expect(p.peakContext, 12501);
      expect(p.tools, <String, int>{'Bash': 2});
      expect(p.leakedTools, isEmpty);
      final AgentOutcome o = p.outcome(1);
      expect(o.subtype, 'crash');
      expect(o.usage.total, p.streamed.total);
      expect(o.peakContext, 12501);
      expect(o.calls, 3);
    });

    test('MCP tools in the init event are a leak', () {
      final StreamParser p = StreamParser('sid')
        ..add(
          '{"type":"system","subtype":"init","tools":["Bash","mcp__claude_ai_Gmail__x"]}',
        );
      expect(p.leakedTools, <String>['mcp__claude_ai_Gmail__x']);
    });

    test('a run killed by the orchestrator reports why', () {
      final StreamParser p = StreamParser('sid')..add(call('m1', 0, 600000));
      final AgentOutcome o = p.outcome(-15, killedFor: 'budget_exceeded');
      expect(o.subtype, 'budget_exceeded');
      expect(o.isError, isTrue);
      expect(o.usage.total, 600003);
    });

    test('every launch skips MCP servers and carries its token limit', () {
      const AgentSpec spec = AgentSpec(
        role: 'implementer',
        model: 'sonnet',
        effort: 'low',
        maxTurns: 10,
        sessionId: 'sid',
        prompt: 'go',
        systemPrompt: 'sys',
        settingsFile: '/s.json',
        tokenLimit: 500,
      );
      expect(spec.args(), contains('--strict-mcp-config'));
      final AgentSpec fresh = spec.copyWith(sessionId: 'new', prompt: 'again');
      expect(fresh.tokenLimit, 500);
      expect(
        fresh.args(),
        orderedEquals(<dynamic>[
          '-p',
          'again',
          '--output-format',
          'stream-json',
          '--verbose',
          '--model',
          'sonnet',
          '--effort',
          'low',
          '--max-turns',
          '10',
          '--permission-mode',
          'dontAsk',
          '--setting-sources',
          'project',
          '--strict-mcp-config',
          '--settings',
          '/s.json',
          '--append-system-prompt',
          'sys',
          '--session-id',
          'new',
        ]),
      );
      expect(spec.copyWith(tokenLimit: 9).tokenLimit, 9);
      expect(spec.args(), contains('--append-system-prompt'));
    });

    test('a replacing spec sends --system-prompt instead', () {
      const AgentSpec spec = AgentSpec(
        role: 'implementer',
        model: 'sonnet',
        effort: 'low',
        maxTurns: 10,
        sessionId: 'sid',
        prompt: 'go',
        systemPrompt: 'sys',
        settingsFile: '/s.json',
        replaceSystemPrompt: true,
      );
      expect(spec.args(), contains('--system-prompt'));
      expect(spec.args(), isNot(contains('--append-system-prompt')));
      expect(spec.copyWith(prompt: 'x').replaceSystemPrompt, isTrue);
    });
  });

  group('agent settings', () {
    const SandboxLayout layout = SandboxLayout(
      worktree: '/w/frontend-wk-t',
      gitCommonDir: '/w/.git/modules/frontend',
      sdk: '/sdk',
      home: '/h',
      hostSockets: <String>['/run/user/1000', '/run/dbus', '/run/docker.sock'],
    );

    test('writers get cache holes; protected paths are write-denied twice', () {
      final Map<String, Object?> s = agentSettings(
        layout,
        role('implementer'),
        tooling: '/state/tooling',
        files: const IoFileStore(),
      );
      final Map<String, Object?> sandbox =
          s['sandbox']! as Map<String, Object?>;
      final Map<String, Object?> fs =
          sandbox['filesystem']! as Map<String, Object?>;
      expect(fs['allowWrite'], contains('/sdk'));
      expect(
        fs['denyRead'],
        orderedEquals(<dynamic>[
          '~/',
          '/run/user/1000',
          '/run/dbus',
          '/run/docker.sock',
          '/w/frontend-wk-t/**/.env.prod',
          '/w/frontend-wk-t/**/.env.staging',
        ]),
      );
      expect(fs['denyWrite'], contains('/w/frontend-wk-t/tool'));
      expect(sandbox['allowUnsandboxedCommands'], isFalse);
      final Map<String, Object?> perms =
          s['permissions']! as Map<String, Object?>;
      expect(perms['allow'], contains('Edit(//w/frontend-wk-t/**)'));
      expect(perms['deny'], contains('Edit(//w/frontend-wk-t/tool/**)'));
      final Map<String, Object?> hooks = s['hooks']! as Map<String, Object?>;
      expect(
        hooks.keys,
        orderedEquals(<dynamic>['SessionStart', 'PreToolUse', 'PostToolUse']),
      );
    });

    group('under self hosting', () {
      late Directory wt;
      late SandboxLayout self;

      setUp(() {
        wt = Directory.systemTemp.createTempSync('agent_settings_');
        for (final String d in <String>['agentctl', 'setup', 'ci']) {
          Directory('${wt.path}/tool/$d').createSync(recursive: true);
        }
        self = SandboxLayout(
          worktree: wt.path,
          gitCommonDir: '/w/.git/modules/frontend',
          sdk: '/sdk',
          home: '/h',
        );
      });
      tearDown(() => wt.deleteSync(recursive: true));

      List<Object?> denyWrite({required bool selfHosting}) =>
          ((agentSettings(
                        self,
                        role('implementer'),
                        tooling: '/state/tooling',
                        files: const IoFileStore(),
                        selfHosting: selfHosting,
                      )['sandbox']!
                      as Map<String, Object?>)['filesystem']!
                  as Map<String, Object?>)['denyWrite']!
              as List<Object?>;

      List<Object?> permissionDenies({required bool selfHosting}) =>
          (agentSettings(
                    self,
                    role('implementer'),
                    tooling: '/state/tooling',
                    files: const IoFileStore(),
                    selfHosting: selfHosting,
                  )['permissions']!
                  as Map<String, Object?>)['deny']!
              as List<Object?>;

      test('denies writes to every tool entry but agentctl (A10)', () {
        final List<Object?> write = denyWrite(selfHosting: true);
        expect(
          write,
          orderedEquals(<dynamic>[
            '/sdk/.git',
            '/sdk/bin/flutter',
            '/sdk/bin/dart',
            '/sdk/bin/internal',
            '/sdk/packages',
            '/sdk/bin/cache/dart-sdk',
            '/sdk/bin/cache/artifacts',
            '/sdk/bin/cache/pkg',
            '/sdk/bin/cache/flutter_tools.snapshot',
            '/sdk/bin/cache/flutter_tools.stamp',
            '/sdk/bin/cache/flutter.version.json',
            '/sdk/bin/cache/flutter_web_sdk',
            '${wt.path}/tool/ci',
            '${wt.path}/tool/setup',
            '${wt.path}/tool/agentctl/analysis_options.yaml',
            '${wt.path}/.claude',
            '${wt.path}/.github',
            '${wt.path}/docs',
            '${wt.path}/justfile',
            '${wt.path}/CLAUDE.md',
            '${wt.path}/AGENTS.md',
            '${wt.path}/melos.yaml',
            '${wt.path}/analysis_options.yaml',
            '${wt.path}/pubspec.yaml',
            '${wt.path}/.git',
            '${wt.path}/**/analysis_options.yaml',
          ]),
        );
        expect(write, isNot(contains('${wt.path}/tool')));
        expect(write, isNot(contains('${wt.path}/tool/agentctl')));
        final List<Object?> deny = permissionDenies(selfHosting: true);
        expect(
          deny,
          orderedEquals(<dynamic>[
            'Read(**/.env.prod)',
            'Read(**/.env.staging)',
            'Read(**/tls/**)',
            ..._secretCliDenies,
            'Read(/${wt.path}/.agent/runs/**)',
            'Edit(/${wt.path}/tool/ci)',
            'Edit(/${wt.path}/tool/ci/**)',
            'Write(/${wt.path}/tool/ci)',
            'Write(/${wt.path}/tool/ci/**)',
            'Edit(/${wt.path}/tool/setup)',
            'Edit(/${wt.path}/tool/setup/**)',
            'Write(/${wt.path}/tool/setup)',
            'Write(/${wt.path}/tool/setup/**)',
            'Edit(/${wt.path}/tool/agentctl/analysis_options.yaml)',
            'Edit(/${wt.path}/tool/agentctl/analysis_options.yaml/**)',
            'Write(/${wt.path}/tool/agentctl/analysis_options.yaml)',
            'Write(/${wt.path}/tool/agentctl/analysis_options.yaml/**)',
            'Edit(/${wt.path}/.claude)',
            'Edit(/${wt.path}/.claude/**)',
            'Write(/${wt.path}/.claude)',
            'Write(/${wt.path}/.claude/**)',
            'Edit(/${wt.path}/.github)',
            'Edit(/${wt.path}/.github/**)',
            'Write(/${wt.path}/.github)',
            'Write(/${wt.path}/.github/**)',
            'Edit(/${wt.path}/docs)',
            'Edit(/${wt.path}/docs/**)',
            'Write(/${wt.path}/docs)',
            'Write(/${wt.path}/docs/**)',
            'Edit(/${wt.path}/justfile)',
            'Edit(/${wt.path}/justfile/**)',
            'Write(/${wt.path}/justfile)',
            'Write(/${wt.path}/justfile/**)',
            'Edit(/${wt.path}/CLAUDE.md)',
            'Edit(/${wt.path}/CLAUDE.md/**)',
            'Write(/${wt.path}/CLAUDE.md)',
            'Write(/${wt.path}/CLAUDE.md/**)',
            'Edit(/${wt.path}/AGENTS.md)',
            'Edit(/${wt.path}/AGENTS.md/**)',
            'Write(/${wt.path}/AGENTS.md)',
            'Write(/${wt.path}/AGENTS.md/**)',
            'Edit(/${wt.path}/melos.yaml)',
            'Edit(/${wt.path}/melos.yaml/**)',
            'Write(/${wt.path}/melos.yaml)',
            'Write(/${wt.path}/melos.yaml/**)',
            'Edit(/${wt.path}/analysis_options.yaml)',
            'Edit(/${wt.path}/analysis_options.yaml/**)',
            'Write(/${wt.path}/analysis_options.yaml)',
            'Write(/${wt.path}/analysis_options.yaml/**)',
            'Edit(/${wt.path}/pubspec.yaml)',
            'Edit(/${wt.path}/pubspec.yaml/**)',
            'Write(/${wt.path}/pubspec.yaml)',
            'Write(/${wt.path}/pubspec.yaml/**)',
            'Edit(/${wt.path}/.git)',
            'Edit(/${wt.path}/.git/**)',
            'Write(/${wt.path}/.git)',
            'Write(/${wt.path}/.git/**)',
            'Edit(/${wt.path}/**/analysis_options.yaml)',
            'Write(/${wt.path}/**/analysis_options.yaml)',
            'WebFetch',
            'WebSearch',
            'Agent',
            'Task',
          ]),
        );
        expect(deny, isNot(contains('Edit(/${wt.path}/tool/**)')));
        expect(deny, isNot(contains('Write(/${wt.path}/tool/agentctl/**)')));
      });

      test('denies tool/agentctl/analysis_options.yaml, docs, justfile and '
          '.git (A10)', () {
        final List<Object?> write = denyWrite(selfHosting: true);
        expect(
          write,
          orderedEquals(<dynamic>[
            '/sdk/.git',
            '/sdk/bin/flutter',
            '/sdk/bin/dart',
            '/sdk/bin/internal',
            '/sdk/packages',
            '/sdk/bin/cache/dart-sdk',
            '/sdk/bin/cache/artifacts',
            '/sdk/bin/cache/pkg',
            '/sdk/bin/cache/flutter_tools.snapshot',
            '/sdk/bin/cache/flutter_tools.stamp',
            '/sdk/bin/cache/flutter.version.json',
            '/sdk/bin/cache/flutter_web_sdk',
            '${wt.path}/tool/ci',
            '${wt.path}/tool/setup',
            '${wt.path}/tool/agentctl/analysis_options.yaml',
            '${wt.path}/.claude',
            '${wt.path}/.github',
            '${wt.path}/docs',
            '${wt.path}/justfile',
            '${wt.path}/CLAUDE.md',
            '${wt.path}/AGENTS.md',
            '${wt.path}/melos.yaml',
            '${wt.path}/analysis_options.yaml',
            '${wt.path}/pubspec.yaml',
            '${wt.path}/.git',
            '${wt.path}/**/analysis_options.yaml',
          ]),
        );
        expect(
          permissionDenies(selfHosting: true),
          orderedEquals(<dynamic>[
            'Read(**/.env.prod)',
            'Read(**/.env.staging)',
            'Read(**/tls/**)',
            ..._secretCliDenies,
            'Read(/${wt.path}/.agent/runs/**)',
            'Edit(/${wt.path}/tool/ci)',
            'Edit(/${wt.path}/tool/ci/**)',
            'Write(/${wt.path}/tool/ci)',
            'Write(/${wt.path}/tool/ci/**)',
            'Edit(/${wt.path}/tool/setup)',
            'Edit(/${wt.path}/tool/setup/**)',
            'Write(/${wt.path}/tool/setup)',
            'Write(/${wt.path}/tool/setup/**)',
            'Edit(/${wt.path}/tool/agentctl/analysis_options.yaml)',
            'Edit(/${wt.path}/tool/agentctl/analysis_options.yaml/**)',
            'Write(/${wt.path}/tool/agentctl/analysis_options.yaml)',
            'Write(/${wt.path}/tool/agentctl/analysis_options.yaml/**)',
            'Edit(/${wt.path}/.claude)',
            'Edit(/${wt.path}/.claude/**)',
            'Write(/${wt.path}/.claude)',
            'Write(/${wt.path}/.claude/**)',
            'Edit(/${wt.path}/.github)',
            'Edit(/${wt.path}/.github/**)',
            'Write(/${wt.path}/.github)',
            'Write(/${wt.path}/.github/**)',
            'Edit(/${wt.path}/docs)',
            'Edit(/${wt.path}/docs/**)',
            'Write(/${wt.path}/docs)',
            'Write(/${wt.path}/docs/**)',
            'Edit(/${wt.path}/justfile)',
            'Edit(/${wt.path}/justfile/**)',
            'Write(/${wt.path}/justfile)',
            'Write(/${wt.path}/justfile/**)',
            'Edit(/${wt.path}/CLAUDE.md)',
            'Edit(/${wt.path}/CLAUDE.md/**)',
            'Write(/${wt.path}/CLAUDE.md)',
            'Write(/${wt.path}/CLAUDE.md/**)',
            'Edit(/${wt.path}/AGENTS.md)',
            'Edit(/${wt.path}/AGENTS.md/**)',
            'Write(/${wt.path}/AGENTS.md)',
            'Write(/${wt.path}/AGENTS.md/**)',
            'Edit(/${wt.path}/melos.yaml)',
            'Edit(/${wt.path}/melos.yaml/**)',
            'Write(/${wt.path}/melos.yaml)',
            'Write(/${wt.path}/melos.yaml/**)',
            'Edit(/${wt.path}/analysis_options.yaml)',
            'Edit(/${wt.path}/analysis_options.yaml/**)',
            'Write(/${wt.path}/analysis_options.yaml)',
            'Write(/${wt.path}/analysis_options.yaml/**)',
            'Edit(/${wt.path}/pubspec.yaml)',
            'Edit(/${wt.path}/pubspec.yaml/**)',
            'Write(/${wt.path}/pubspec.yaml)',
            'Write(/${wt.path}/pubspec.yaml/**)',
            'Edit(/${wt.path}/.git)',
            'Edit(/${wt.path}/.git/**)',
            'Write(/${wt.path}/.git)',
            'Write(/${wt.path}/.git/**)',
            'Edit(/${wt.path}/**/analysis_options.yaml)',
            'Write(/${wt.path}/**/analysis_options.yaml)',
            'WebFetch',
            'WebSearch',
            'Agent',
            'Task',
          ]),
        );
      });

      test('(guard) without the flag denies tool whole (A10, A28)', () {
        expect(denyWrite(selfHosting: false), contains('${wt.path}/tool'));
        expect(
          denyWrite(selfHosting: false),
          isNot(contains('${wt.path}/tool/setup')),
        );
        expect(
          permissionDenies(selfHosting: false),
          contains('Edit(/${wt.path}/tool/**)'),
        );
      });
    });

    test('commonEnv carries AGENT_SELF_HOSTING=1 only under the flag', () {
      Map<String, String> env({required bool selfHosting}) => commonEnv(
        topic: 't',
        chain: 3,
        worktree: '/w/t',
        sdk: '/sdk',
        paths: StatePaths('/state/t', files: const IoFileStore()),
        selfHosting: selfHosting,
      );
      expect(env(selfHosting: true)['AGENT_SELF_HOSTING'], '1');
      expect(env(selfHosting: false), isNot(contains('AGENT_SELF_HOSTING')));
      expect(env(selfHosting: false), containsPair('AGENT_CHAIN', '03'));
      expect(env(selfHosting: false), containsPair('AGENT_BIN', isA<String>()));
    });

    test("only the SDK's bin/cache and none of the pub cache is writable", () {
      const SandboxLayout sdkLayout = SandboxLayout(
        worktree: '/w/frontend-wk-t',
        gitCommonDir: '/w/.git/modules/frontend',
        sdk: '/sdk',
        home: '/h',
        sdkEntries: <String>[
          '.git',
          'bin',
          'bin/cache',
          'bin/flutter',
          'dev',
          'engine',
        ],
      );
      final Map<String, Object?> s = agentSettings(
        sdkLayout,
        role('implementer'),
        tooling: '/state/tooling',
        files: const IoFileStore(),
      );
      final Map<String, Object?> fs =
          (s['sandbox']! as Map<String, Object?>)['filesystem']!
              as Map<String, Object?>;
      expect(fs['allowRead'], contains('/h/.pub-cache'));
      final List<dynamic> writable = fs['allowWrite']! as List<dynamic>;
      expect(writable, isNot(contains('/h/.pub-cache')));
      final List<dynamic> denied = fs['denyWrite']! as List<dynamic>;
      expect(
        denied,
        orderedEquals(<dynamic>[
          '/sdk/.git',
          '/sdk/bin/flutter',
          '/sdk/dev',
          '/sdk/engine',
          '/sdk/bin/dart',
          '/sdk/bin/internal',
          '/sdk/packages',
          '/sdk/bin/cache/dart-sdk',
          '/sdk/bin/cache/artifacts',
          '/sdk/bin/cache/pkg',
          '/sdk/bin/cache/flutter_tools.snapshot',
          '/sdk/bin/cache/flutter_tools.stamp',
          '/sdk/bin/cache/flutter.version.json',
          '/sdk/bin/cache/flutter_web_sdk',
          '/w/frontend-wk-t/tool',
          '/w/frontend-wk-t/.claude',
          '/w/frontend-wk-t/.github',
          '/w/frontend-wk-t/docs',
          '/w/frontend-wk-t/justfile',
          '/w/frontend-wk-t/CLAUDE.md',
          '/w/frontend-wk-t/AGENTS.md',
          '/w/frontend-wk-t/melos.yaml',
          '/w/frontend-wk-t/analysis_options.yaml',
          '/w/frontend-wk-t/pubspec.yaml',
          '/w/frontend-wk-t/.git',
          '/w/frontend-wk-t/**/analysis_options.yaml',
        ]),
      );
      expect(denied, isNot(contains('/sdk/bin/cache')));
      expect(denied, isNot(contains('/sdk/bin')));
      expect(denied, isNot(contains('/sdk')));
      expect(
        writable.where((Object? w) => '$w'.startsWith('/h/.pub-cache')),
        isEmpty,
      );
      expect(
        fs['denyWrite'],
        orderedEquals(<dynamic>[
          '/sdk/.git',
          '/sdk/bin/flutter',
          '/sdk/dev',
          '/sdk/engine',
          '/sdk/bin/dart',
          '/sdk/bin/internal',
          '/sdk/packages',
          '/sdk/bin/cache/dart-sdk',
          '/sdk/bin/cache/artifacts',
          '/sdk/bin/cache/pkg',
          '/sdk/bin/cache/flutter_tools.snapshot',
          '/sdk/bin/cache/flutter_tools.stamp',
          '/sdk/bin/cache/flutter.version.json',
          '/sdk/bin/cache/flutter_web_sdk',
          '/w/frontend-wk-t/tool',
          '/w/frontend-wk-t/.claude',
          '/w/frontend-wk-t/.github',
          '/w/frontend-wk-t/docs',
          '/w/frontend-wk-t/justfile',
          '/w/frontend-wk-t/CLAUDE.md',
          '/w/frontend-wk-t/AGENTS.md',
          '/w/frontend-wk-t/melos.yaml',
          '/w/frontend-wk-t/analysis_options.yaml',
          '/w/frontend-wk-t/pubspec.yaml',
          '/w/frontend-wk-t/.git',
          '/w/frontend-wk-t/**/analysis_options.yaml',
        ]),
      );
    });

    test('the gate sandbox overlays the SDK and mounts the pub cache '
        'read-only', () {
      final String script = File('sandbox/run.sh').readAsStringSync();
      expect(script, contains(r'--overlay-src "$SDK" --tmp-overlay "$SDK"'));
      expect(
        script,
        contains(r'--ro-bind "$HOME/.pub-cache" "$HOME/.pub-cache"'),
      );
      final Iterable<String?> binds = RegExp(r'--bind (\S+)')
          .allMatches(script)
          .map((RegExpMatch m) => m[1]);
      expect(binds, isNot(contains(r'"$SDK"')));
      expect(binds.where((String? b) => b!.contains('pub-cache')), isEmpty);
      expect(script, isNot(contains(r'for d in "$HOME/.pub-cache"')));
    });

    test('the gate sandbox hides only existing top-level trees: bwrap '
        'cannot mount under the read-only root', () {
      final String script = File('sandbox/run.sh').readAsStringSync();
      for (final String d in <String>['/home', '/mnt', '/media', '/srv']) {
        expect(script, isNot(contains('--tmpfs $d ')), reason: d);
      }
      expect(script, contains('for d in /home /mnt /media /srv; do'));
      expect(script, contains(r'[[ -d "$d" ]] && args+=(--tmpfs "$d")'));
    });

    test('the gate sandbox binds no protected symlink (CLAUDE.md): bwrap '
        'cannot mount on one', () {
      final String script = File('sandbox/run.sh').readAsStringSync();
      expect(
        script,
        contains(r'if [[ -e "$WT/$rel" && ! -L "$WT/$rel" ]]; then'),
      );
    });

    test('agents get no network host', () {
      for (final String r in <String>['implementer', 'skeptic']) {
        final Map<String, Object?> s = agentSettings(
          layout,
          role(r),
          tooling: '/state/tooling',
          files: const IoFileStore(),
        );
        final Map<String, Object?> network =
            (s['sandbox']! as Map<String, Object?>)['network']!
                as Map<String, Object?>;
        expect(network['allowedDomains'], isEmpty);
        expect(network['strictAllowlist'], isTrue);
      }
    });

    test('the post-edit hook has time to resolve dependencies', () {
      final Map<String, Object?> s = agentSettings(
        layout,
        role('implementer'),
        tooling: '/state/tooling',
        files: const IoFileStore(),
      );
      final Map<dynamic, dynamic> post =
          ((s['hooks']! as Map<String, Object?>)['PostToolUse']!
                      as List<dynamic>)
                  .single
              as Map<dynamic, dynamic>;
      expect(
        ((post['hooks']! as List<dynamic>).single
            as Map<dynamic, dynamic>)['timeout'],
        300,
      );
    });

    test('every hook runs from the tooling snapshot, not the worktree', () {
      for (final String r in <String>['implementer', 'skeptic']) {
        final Map<String, Object?> hooks =
            agentSettings(
                  layout,
                  role(r),
                  tooling: '/state/tooling',
                  files: const IoFileStore(),
                )['hooks']!
                as Map<String, Object?>;
        final List<String> commands = <String>[
          for (final Object? event in hooks.values)
            for (final dynamic matcher in event! as List<dynamic>)
              for (final dynamic h
                  in (matcher as Map<dynamic, dynamic>)['hooks']
                      as List<dynamic>)
                '${(h as Map<dynamic, dynamic>)['command']}',
        ];
        expect(commands, isNotEmpty);
        expect(commands, everyElement(startsWith('"/state/tooling/')));
      }
    });

    test("the worktree's .git pointer is write-denied", () {
      final Map<String, Object?> s = agentSettings(
        layout,
        role('implementer'),
        tooling: '/state/tooling',
        files: const IoFileStore(),
      );
      final Map<String, Object?> fs =
          (s['sandbox']! as Map<dynamic, dynamic>)['filesystem']!
              as Map<String, Object?>;
      expect(fs['denyWrite'], contains('/w/frontend-wk-t/.git'));
      expect(
        (s['permissions']! as Map<dynamic, dynamic>)['deny'],
        orderedEquals(<dynamic>[
          'Read(**/.env.prod)',
          'Read(**/.env.staging)',
          'Read(**/tls/**)',
          ..._secretCliDenies,
          'Read(//w/frontend-wk-t/.agent/runs/**)',
          'Edit(//w/frontend-wk-t/tool)',
          'Edit(//w/frontend-wk-t/tool/**)',
          'Write(//w/frontend-wk-t/tool)',
          'Write(//w/frontend-wk-t/tool/**)',
          'Edit(//w/frontend-wk-t/.claude)',
          'Edit(//w/frontend-wk-t/.claude/**)',
          'Write(//w/frontend-wk-t/.claude)',
          'Write(//w/frontend-wk-t/.claude/**)',
          'Edit(//w/frontend-wk-t/.github)',
          'Edit(//w/frontend-wk-t/.github/**)',
          'Write(//w/frontend-wk-t/.github)',
          'Write(//w/frontend-wk-t/.github/**)',
          'Edit(//w/frontend-wk-t/docs)',
          'Edit(//w/frontend-wk-t/docs/**)',
          'Write(//w/frontend-wk-t/docs)',
          'Write(//w/frontend-wk-t/docs/**)',
          'Edit(//w/frontend-wk-t/justfile)',
          'Edit(//w/frontend-wk-t/justfile/**)',
          'Write(//w/frontend-wk-t/justfile)',
          'Write(//w/frontend-wk-t/justfile/**)',
          'Edit(//w/frontend-wk-t/CLAUDE.md)',
          'Edit(//w/frontend-wk-t/CLAUDE.md/**)',
          'Write(//w/frontend-wk-t/CLAUDE.md)',
          'Write(//w/frontend-wk-t/CLAUDE.md/**)',
          'Edit(//w/frontend-wk-t/AGENTS.md)',
          'Edit(//w/frontend-wk-t/AGENTS.md/**)',
          'Write(//w/frontend-wk-t/AGENTS.md)',
          'Write(//w/frontend-wk-t/AGENTS.md/**)',
          'Edit(//w/frontend-wk-t/melos.yaml)',
          'Edit(//w/frontend-wk-t/melos.yaml/**)',
          'Write(//w/frontend-wk-t/melos.yaml)',
          'Write(//w/frontend-wk-t/melos.yaml/**)',
          'Edit(//w/frontend-wk-t/analysis_options.yaml)',
          'Edit(//w/frontend-wk-t/analysis_options.yaml/**)',
          'Write(//w/frontend-wk-t/analysis_options.yaml)',
          'Write(//w/frontend-wk-t/analysis_options.yaml/**)',
          'Edit(//w/frontend-wk-t/pubspec.yaml)',
          'Edit(//w/frontend-wk-t/pubspec.yaml/**)',
          'Write(//w/frontend-wk-t/pubspec.yaml)',
          'Write(//w/frontend-wk-t/pubspec.yaml/**)',
          'Edit(//w/frontend-wk-t/.git)',
          'Edit(//w/frontend-wk-t/.git/**)',
          'Write(//w/frontend-wk-t/.git)',
          'Write(//w/frontend-wk-t/.git/**)',
          'Edit(//w/frontend-wk-t/**/analysis_options.yaml)',
          'Write(//w/frontend-wk-t/**/analysis_options.yaml)',
          'WebFetch',
          'WebSearch',
          'Agent',
          'Task',
        ]),
      );
    });

    test('agents cannot run the secret CLIs or read tls', () {
      final Map<String, Object?> s = agentSettings(
        layout,
        role('implementer'),
        tooling: '/state/tooling',
        files: const IoFileStore(),
      );
      final List<dynamic> deny =
          (s['permissions']! as Map<dynamic, dynamic>)['deny']!
              as List<dynamic>;
      expect(
        deny,
        // lint-allow: smriti/unordered-matchers — the deny list holds other tools too and its order has no meaning
        containsAll(<dynamic>[
          'Bash(secretspec get:*)',
          'Bash(secretspec export:*)',
          'Bash(secretspec run:*)',
          'Bash(secretspec import:*)',
          'Bash(bw:*)',
          'Bash(bws:*)',
          'Bash(secret-tool:*)',
          'Bash(security:*)',
          'Read(**/tls/**)',
        ]),
      );
    });

    test('the gate sandbox mounts exactly the protected paths read-only', () {
      final String script = File('sandbox/run.sh').readAsStringSync();
      final RegExpMatch? list = RegExp(r'\$\{=?AGENT_PROTECTED:-([^}]*)\}')
          .firstMatch(script);
      expect(list, isNotNull, reason: 'run.sh keeps its default list there');
      expect(list![1]!.trim().split(RegExp(r'\s+')).toSet(), <String>{
        'tool',
        '.claude',
        '.github',
        'docs',
        'justfile',
        'CLAUDE.md',
        'AGENTS.md',
        'melos.yaml',
        'analysis_options.yaml',
        'pubspec.yaml',
      });
      expect(script, contains('protected+=(.git)'));
      expect(script, contains(r'--ro-bind "$WT/$rel" "$WT/$rel"'));
    });

    group('the gate sandbox under self hosting', () {
      const String rwBind = r'--bind "$OWN" "$OWN"';
      const String roOptions =
          r'--ro-bind "$OWN/analysis_options.yaml" '
          r'"$OWN/analysis_options.yaml"';
      late String script;
      setUp(() => script = File('sandbox/run.sh').readAsStringSync());

      test('run.sh binds tool/agentctl read-write after the tool ro-bind when '
          'AGENT_SELF_HOSTING is 1 (A12)', () {
        final int protectedLoop = script.indexOf(
          r'for rel in "${protected[@]}"',
        );
        final int bind = script.indexOf(rwBind);
        expect(protectedLoop, isNonNegative);
        expect(bind, greaterThan(protectedLoop));
        final int guard = script.lastIndexOf('if [[', bind);
        expect(script.substring(guard, bind), contains('AGENT_SELF_HOSTING'));
        expect(script.substring(guard, bind), isNot(contains('\nfi\n')));
      });

      test('run.sh ro-binds tool/agentctl/analysis_options.yaml after that '
          'read-write bind (A12)', () {
        final int bind = script.indexOf(rwBind);
        expect(bind, isNonNegative);
        expect(script.indexOf(roOptions), greaterThan(bind));
      });

      test('run.sh passes AGENT_SELF_HOSTING through clearenv', () {
        final RegExpMatch? loop = RegExp(
          '^for v in ([^;]*); do',
          multiLine: true,
        ).firstMatch(script);
        expect(loop, isNotNull);
        expect(loop![1]!.split(' '), contains('AGENT_SELF_HOSTING'));
      });

      test('(guard) run.sh has no read-write bind of tool/agentctl without '
          'the flag (A12, A28)', () {
        final String withoutFlag = script.replaceAll(
          RegExp(
            r'if \[\[ "\$\{AGENT_SELF_HOSTING:-\}" == 1[^\n]*\n.*?\nfi\n',
            dotAll: true,
          ),
          '',
        );
        expect(withoutFlag, isNot(contains(r'--bind "$WT/tool/agentctl"')));
        expect(withoutFlag, isNot(contains(r'--bind "$WT/tool"')));
      });
    });

    test('read-only roles cannot write the worktree and get no edit hooks', () {
      final Map<String, Object?> s = agentSettings(
        layout,
        role('skeptic'),
        tooling: '/state/tooling',
        files: const IoFileStore(),
      );
      final Map<String, Object?> fs =
          (s['sandbox']! as Map<dynamic, dynamic>)['filesystem']!
              as Map<String, Object?>;
      expect(fs['allowWrite'], isEmpty);
      expect(fs['denyWrite'], contains('/w/frontend-wk-t'));
      expect(
        (s['hooks']! as Map<dynamic, dynamic>).containsKey('PostToolUse'),
        isFalse,
      );
      expect(
        ((s['permissions']! as Map<dynamic, dynamic>)['allow']!
                as List<dynamic>)
            .any((Object? r) => '$r'.startsWith('Edit')),
        isFalse,
      );
    });

    Object? unixSockets(SandboxLayout l) =>
        ((agentSettings(
                  l,
                  role('implementer'),
                  tooling: '/state/tooling',
                  files: const IoFileStore(),
                )['sandbox']!
                as Map<dynamic, dynamic>)['network']!
            as Map<dynamic, dynamic>)['allowAllUnixSockets'];

    test('Unix sockets stay blocked unless the AppArmor workaround is on', () {
      expect(unixSockets(layout), isFalse);
      const SandboxLayout ubuntu = SandboxLayout(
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

    test('the workaround follows a blocked nested user namespace', () {
      expect(
        needsUnixSocketWorkaround('0\n', nestedUsernsBlocked: true),
        isTrue,
      );
      expect(needsUnixSocketWorkaround(null), isFalse);
      expect(
        needsUnixSocketWorkaround(null, nestedUsernsBlocked: true),
        isTrue,
      );
    });

    test(
      'host socket candidates cover containers, multiplexers and agents',
      () {
        final List<String> c = hostSocketCandidates(
          const Some<int>(1000),
          <String>['ssh-XyZ', 'other', 'tmux-1000'],
        );
        expect(
          c,
          orderedEquals(<String>[
            '/run/user/1000',
            '/run/dbus',
            '/tmp/.X11-unix',
            '/tmp/.ICE-unix',
            '/tmp/tmux-1000',
            '/run/screen',
            '/run/docker.sock',
            '/run/containerd',
            '/run/podman',
            '/run/libvirt',
            '/run/snapd.socket',
            '/run/snapd-snap.socket',
            '/tmp/ssh-XyZ',
          ]),
        );
        expect(c, isNot(contains('/tmp/other')));
      },
    );

    test('a host without a uid has no host socket candidates', () {
      expect(
        hostSocketCandidates(const None(), <String>['ssh-XyZ', 'tmux-1000']),
        isEmpty,
      );
    });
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
      final Directory root = Directory.systemTemp.createTempSync('sdk');
      addTearDown(() => root.deleteSync(recursive: true));
      const IoFileStore files = IoFileStore();
      expect(
        flutterSdkProblem(root.path, files: files),
        contains('bin/flutter'),
      );
      File('${root.path}/bin/${Platform.isWindows ? 'flutter.bat' : 'flutter'}')
          .createSync(recursive: true);
      expect(flutterSdkProblem(root.path, files: files), contains('dart-sdk'));
      Directory('${root.path}/bin/cache/dart-sdk').createSync(recursive: true);
      expect(flutterSdkProblem(root.path, files: files), isNull);
    });

    test('tools the sandboxes run must be on the fixed system PATH', () {
      final Set<String> present = <String>{'/usr/bin/zsh', '/usr/bin/git'};
      expect(toolsOffSandboxPath(present.contains), <String>['just']);
      expect(toolsOffSandboxPath((String p) => true), isEmpty);
    });

    test('on NixOS the system profile joins the sandbox PATH', () {
      final Set<String> nixos = <String>{
        '/etc/NIXOS',
        '/run/current-system/sw/bin/zsh',
        '/run/current-system/sw/bin/git',
      };
      expect(toolsOffSandboxPath(nixos.contains), <String>['just']);
      nixos.add('/run/current-system/sw/bin/just');
      expect(toolsOffSandboxPath(nixos.contains), isEmpty);
      expect(sandboxPathFor(nixos.contains), <String>[
        ...sandboxPath,
        '/run/current-system/sw/bin',
      ]);
      // Elsewhere the profile dir is ignored, even if a tool sits there.
      final Set<String> other = nixos.difference(<String>{'/etc/NIXOS'});
      expect(sandboxPathFor(other.contains), sandboxPath);
      expect(toolsOffSandboxPath(other.contains), hasLength(3));
    });

    test('on NixOS the nix store dirs of PATH join the sandbox PATH', () {
      const String path =
          '/home/me/bin:/nix/store/a-just/bin:/nix/store/b-gone/bin';
      final Set<String> nixos = <String>{
        '/etc/NIXOS',
        '/run/current-system/sw/bin/zsh',
        '/run/current-system/sw/bin/git',
        '/home/me/bin',
        '/home/me/bin/just',
        '/nix/store/a-just/bin',
      };
      expect(toolsOffSandboxPath(nixos.contains, path: path), <String>['just']);
      nixos.add('/nix/store/a-just/bin/just');
      expect(toolsOffSandboxPath(nixos.contains, path: path), isEmpty);
      expect(sandboxPathFor(nixos.contains, path: path), <String>[
        ...sandboxPath,
        nixosSystemBin,
        '/nix/store/a-just/bin',
      ]);
      final Set<String> other = nixos.difference(<String>{'/etc/NIXOS'});
      expect(sandboxPathFor(other.contains, path: path), sandboxPath);
    });

    test(
      'socat is a required tool off Windows (the agent sandbox needs it)',
      () {
        expect(
          requiredTools(),
          Platform.isWindows ? isNot(contains('socat')) : contains('socat'),
        );
      },
    );
  });

  group('worktree setup copies only the TLS dir', () {
    test('copies the tls dir and writes no env file', () async {
      final Fixture main = await Fixture.create();
      final Fixture wt = await Fixture.create();
      addTearDown(main.dispose);
      addTearDown(wt.dispose);
      main
        ..write('$tlsDir/cert.pem', 'CERT')
        ..write('$tlsDir/key.pem', 'KEY')
        ..write('packages/core/env/.env.dev', 'API_URL=https://real\n');

      expect(copyLocalEnv(main.ws, wt.ws), hasLength(1));
      expect(wt.ws.read('$tlsDir/cert.pem'), 'CERT');
      expect(wt.ws.read('$tlsDir/key.pem'), 'KEY');
      expect(wt.ws.exists('packages/core/env/.env.dev'), isFalse);
      expect(wt.ws.exists('packages/core/env/.env.example'), isFalse);
    });

    test('copies nothing when the main checkout has no tls dir', () async {
      final Fixture main = await Fixture.create();
      final Fixture wt = await Fixture.create();
      addTearDown(main.dispose);
      addTearDown(wt.dispose);

      expect(copyLocalEnv(main.ws, wt.ws), isEmpty);
      expect(wt.ws.exists(tlsDir), isFalse);
    });

    test('copies nothing when the host sets no tls_dir', () async {
      HostProfile.current = const HostProfile(tlsDir: null);
      addTearDown(HostProfile.reset);
      final Fixture main = await Fixture.create();
      final Fixture wt = await Fixture.create();
      addTearDown(main.dispose);
      addTearDown(wt.dispose);
      main.write('apps/smriti/tls/cert.pem', 'CERT');

      expect(copyLocalEnv(main.ws, wt.ws), isEmpty);
      expect(wt.ws.exists('apps/smriti/tls'), isFalse);
    });
  });

  group('red verdict', () {
    List<String> verdict({
      String tdd = 'characterize',
      List<String> missing = const <String>[],
      List<String> failing = const <String>[],
      List<String> libChanges = const <String>[],
      bool stubsDeclared = false,
      int stubs = 0,
      bool fix = false,
      List<String> passing = const <String>[],
      int wrongReason = 0,
    }) => redProblems(
      tdd: tdd,
      fix: fix,
      evidence: RedEvidence(
        missing: missing,
        failing: failing,
        passing: passing,
        wrongReason: wrongReason,
        libChanges: libChanges,
        stubsDeclared: stubsDeclared,
        stubs: stubs,
      ),
    );

    test('characterize red passes when every case exists and passes (A47)', () {
      expect(verdict(), isEmpty);
    });

    test('characterize red fails naming each failing case (A48)', () {
      final List<String> problems = verdict(
        failing: <String>[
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
      expect(
        verdict(libChanges: <String>['packages/core/lib/src/a.dart']),
        <String>[
          'characterize: lib file(s) changed: packages/core/lib/src/a.dart',
        ],
      );
    });

    test('strict red still fails when no planned case fails', () {
      expect(verdict(tdd: 'strict'), <String>[
        'no planned case fails — nothing is pinned by these tests',
      ]);
      expect(
        verdict(tdd: 'strict', failing: <String>['test/a_test.dart: "x"']),
        isEmpty,
      );
    });

    test(
      'strict red fails for every case that passes, and for setup errors',
      () {
        expect(
          verdict(
            tdd: 'strict',
            failing: <String>['test/a_test.dart: "x"'],
            passing: <String>['test/a_test.dart: "y"', 'test/a_test.dart: "z"'],
            wrongReason: 1,
          ),
          <String>[
            '2 planned case(s) pass before any implementation',
            '1 case(s) fail on test setup, not on the behaviour',
          ],
        );
      },
    );

    test('--fix tolerates passing cases and setup errors', () {
      expect(
        verdict(
          tdd: 'strict',
          fix: true,
          passing: <String>['test/a_test.dart: "y"'],
          wrongReason: 1,
        ),
        isEmpty,
      );
    });

    test('characterize ignores the strict-only verdicts', () {
      expect(
        verdict(passing: <String>['test/a_test.dart: "y"'], wrongReason: 1),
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
      final Step step = stepWithStubs(
        '  // signature change only; not a tdd-stub\n  void f({required int a});\n',
      );
      expect(step.stubsThrow, isFalse);
    });
  });

  group('gate failure fingerprint', () {
    GateOutcome fail(Map<String, Object?> json) => GateOutcome(1, json, '');

    test('ignores the report, agent_* keys, the gate name and key order', () {
      final GateOutcome a = fail(<String, Object?>{
        'gate': 'red',
        'summary': '4 planned case(s) missing',
        'report': '/tmp/a.txt',
        'failing_tests': <String>['x', 'y'],
      });
      final GateOutcome b = fail(<String, Object?>{
        'failing_tests': <String>['x', 'y'],
        'agent_dispute': 'it is wrong',
        'agent_blocked': 'stuck',
        'agent_budget': 'over',
        'summary': '4 planned case(s) missing',
        'report': '/tmp/b.txt',
      });
      expect(a.fingerprint, b.fingerprint);
      expect(a.fingerprint, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('ignores key order inside nested maps, not list order', () {
      expect(
        fail(<String, Object?>{
          'pkgs': <String, int>{'a': 1, 'b': 2},
        }).fingerprint,
        fail(<String, Object?>{
          'pkgs': <String, int>{'b': 2, 'a': 1},
        }).fingerprint,
      );
      expect(
        fail(<String, Object?>{
          'l': <int>[1, 2],
        }).fingerprint,
        isNot(
          fail(<String, Object?>{
            'l': <int>[2, 1],
          }).fingerprint,
        ),
      );
    });

    test('differs when failing_tests differs', () {
      expect(
        fail(<String, Object?>{
          'summary': 's',
          'failing_tests': <String>['x'],
        }).fingerprint,
        isNot(
          fail(<String, Object?>{
            'summary': 's',
            'failing_tests': <String>['y'],
          }).fingerprint,
        ),
      );
    });

    test('leaves the verdict untouched', () {
      final GateOutcome g = fail(<String, Object?>{
        'gate': 'red',
        'report': 'r',
        'summary': 's',
      })..fingerprint;
      expect(g.json.keys, orderedEquals(<String>['gate', 'report', 'summary']));
    });
  });

  group('the skeptic schema', () {
    test('asks for a verdict per finding id', () {
      final Map<String, Object?> schema = role('skeptic').schema;
      expect(schema['required'], <String>['verdicts']);
      final Map<String, Object?> verdicts =
          (schema['properties']! as Map<dynamic, dynamic>)['verdicts']!
              as Map<String, Object?>;
      expect(verdicts['type'], 'array');
      final Map<String, Object?> item =
          verdicts['items']! as Map<String, Object?>;
      expect(item['required'], <String>['id', 'refuted', 'reasoning']);
      expect(
        ((item['properties']! as Map<dynamic, dynamic>)['refuted']!
            as Map<dynamic, dynamic>)['type'],
        'boolean',
      );
    });
  });

  group('briefs', () {
    test('pull the cited Decisions and acceptance examples', () {
      const String plan =
          '| # | Topic | Decision |\n| --- | --- | --- |\n| D1 | a | x |\n| **D2** | b | y |\n| D3 | c | z |\n';
      expect(
        decisionRows(plan, <String>['D2', 'D3']),
        contains('| **D2** | b | y |'),
      );
      expect(
        decisionRows(plan, <String>['D2', 'D3']),
        isNot(contains('| D1 |')),
      );
      const String req = '- **A1** — Given one\n- **A2** — Given two\n';
      expect(
        acceptanceLines(req, citedExamples('case "x (A2)"')),
        '- **A2** — Given two',
      );
    });

    test('show the latest failure in full and earlier ones as a line', () {
      final GateOutcome first = GateOutcome(1, <String, Object?>{
        'summary': 'one failed',
      }, '');
      final GateOutcome last = GateOutcome(1, <String, Object?>{
        'summary': 'two failed',
        'x': 1,
      }, '')..evidence = '# verify\nExpected: 3';
      final String text = failuresSection(<GateOutcome>[first, last]);
      expect(text, contains('- Failure 1: one failed'));
      expect(text, contains('"x": 1'));
      expect(text, contains('Expected: 3'));
      expect(text, isNot(contains('"summary": "one failed"')));
      expect(failuresSection(<GateOutcome>[]), isEmpty);
    });

    test('say so when the last two failures are identical', () {
      GateOutcome fail(Map<String, Object?> extra) => GateOutcome(
        1,
        <String, Object?>{'summary': 'no test fails', ...extra},
        '',
      );
      final String same = failuresSection(<GateOutcome>[
        fail(<String, Object?>{'report': 'a'}),
        fail(<String, Object?>{'report': 'b', 'agent_dispute': 'x'}),
      ]);
      expect(same, contains('changed nothing the gate can see'));
      expect(same, contains('return `test_dispute`'));
      expect(
        same.indexOf('changed nothing'),
        lessThan(same.indexOf('### Failure 2')),
      );
      expect(
        failuresSection(<GateOutcome>[
          fail(<String, Object?>{'failing_tests': 1}),
          fail(<String, Object?>{'failing_tests': 2}),
        ]),
        isNot(contains('changed nothing')),
      );
      expect(
        failuresSection(<GateOutcome>[fail(<String, Object?>{})]),
        isNot(contains('changed nothing')),
      );
    });

    test("report evidence keeps each entry's tail, within a line cap", () {
      final String evidence = reportEvidence(
        <String, Object?>{
          'pkg.output': List<String>.generate(
            30,
            (int i) => 'line $i',
          ).join('\n'),
          'verify: x': 'boom',
          'empty': '',
        },
        perEntry: 5,
        maxLines: 8,
      );
      expect(evidence.split('\n'), <String>[
        '# pkg.output (tail)',
        'line 25',
        'line 26',
        'line 27',
        'line 28',
        'line 29',
        '# verify: x',
        'boom',
      ]);
    });
  });

  group('briefs with linked notes', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    const String stepPath = 'docs/specs/topic/chains/01-first/01-01-a.md';

    void note(String name, String body, {bool frontmatter = true}) => f.write(
      'docs/specs/topic/notes/$name.md',
      frontmatter ? '---\ntags:\n  - spec-note\n---\n$body\n' : '$body\n',
    );

    String brief(String stepBody) {
      f.write(stepPath, '${stepFile(id: '01-01')}\n$stepBody\n');
      final Plan plan = Plan.load(f.ws, 'topic');
      return stepContext(
        f.ws,
        plan,
        plan.step('01-01'),
        role('implementer'),
        budgets: budgetsOf(f),
      ).text;
    }

    test('the brief inlines each linked note once, in first-appearance '
        'order (A4)', () {
      note('alpha', 'ALPHA-BODY');
      note('beta', 'BETA-BODY');
      final String text = brief(
        '[[specs/topic/notes/beta|Beta]] [[specs/topic/notes/alpha]] '
        r'[[specs/topic/notes/beta#Heading]] [[specs/topic/notes/alpha\|x]]',
      );
      expect(text, contains('Linked notes'));
      expect('BETA-BODY'.allMatches(text), hasLength(1));
      expect('ALPHA-BODY'.allMatches(text), hasLength(1));
      expect(text.indexOf('BETA-BODY'), lessThan(text.indexOf('ALPHA-BODY')));
    });

    test('the brief does not inline guide or other vault links (A4)', () {
      f.write('docs/guides/testing.md', 'GUIDE-BODY\n');
      note('alpha', 'ALPHA-BODY');
      final String text = brief(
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
      final String text = brief('[[specs/topic/notes/alpha]]');
      expect(text, contains('ALPHA-BODY'));
      expect(text, isNot(contains('BETA-BODY')));
    });

    test('an inlined note has its frontmatter stripped', () {
      note('alpha', 'ALPHA-BODY');
      final String text = brief('[[specs/topic/notes/alpha]]');
      expect(text, contains('### alpha'));
      expect(text, contains('ALPHA-BODY'));
      expect(text, isNot(contains('spec-note')));
    });

    test('a link to a note that does not exist is not inlined', () {
      final String text = brief('[[specs/topic/notes/missing]]');
      expect(text, isNot(contains('### missing')));
      expect(text, isNot(contains('Linked notes')));
    });

    test('an acceptance example keeps its continuation lines and stops '
        'before the next (A6)', () {
      const String req =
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
        acceptanceLines(req, <String>{'A2'}),
        '- **A2** — Given two\n  continues here\n  and here',
      );
      expect(
        acceptanceLines(req, <String>{'A1', 'A3'}),
        '- **A1** — Given one\n  and more of one\n- **A3** — Given three',
      );
    });
  });

  group('briefs read entries under self hosting', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    const String agentctlFile = 'tool/agentctl/lib/src/thing.dart';
    const String docsFile = 'docs/guides/testing.md';

    List<String> inlined({required bool selfHosting}) {
      f
        ..write(agentctlFile, 'int thing() => 1;\n')
        ..write(docsFile, 'GUIDE-BODY\n')
        ..write(
          'docs/specs/topic/requirements.md',
          '---\nstatus: Draft\n'
              '${selfHosting ? 'self_hosting: true\n' : ''}---\n# Topic\n',
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{'read': '[$agentctlFile, $docsFile]'},
          ),
        );
      final Plan plan = Plan.load(f.ws, 'topic');
      return stepContext(
        f.ws,
        plan,
        plan.step('01-01'),
        role('implementer'),
        budgets: budgetsOf(f),
      ).inlined;
    }

    test('under the flag a tool/agentctl read entry is not inlined into the '
        'brief (A30)', () {
      expect(
        inlined(selfHosting: true),
        isNot(contains(f.ws.abs(agentctlFile))),
      );
    });

    test('under the flag a docs read entry is still inlined (A30)', () {
      expect(inlined(selfHosting: true), contains(f.ws.abs(docsFile)));
    });

    test('(guard) without the flag a tool/agentctl read entry is inlined '
        '(A30, A28)', () {
      expect(inlined(selfHosting: false), contains(f.ws.abs(agentctlFile)));
    });
  });

  group('harness kit and scoped lessons', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    const String stepPath = 'docs/specs/topic/chains/01-first/01-01-a.md';
    const String exemplar = 'packages/demo/test/shape_test.dart';
    const String guide =
        '# Testing\n\n## Harness pitfalls\n\n- HARNESS-RULE\n\n## Other\n\nOTHER\n';

    String line(String date, String tag, String what) =>
        '- **$date** · ${tag.isEmpty ? '' : '[$tag] '}$what **Rule:** r '
        '([t chain 01](u))';

    void lessons(String audience, List<String> lines) => f.write(
      lessonsPath(audience),
      '# Lessons: $audience\n\nintro\n${lines.join('\n')}\n',
    );

    String brief(
      String roleName, {
      String tdd = 'behaviour',
      String extra = '',
    }) {
      f.write(stepPath, stepFile(id: '01-01', tdd: tdd, extra: extra));
      final Plan plan = Plan.load(f.ws, 'topic');
      return stepContext(
        f.ws,
        plan,
        plan.step('01-01'),
        role(roleName),
        budgets: budgetsOf(f),
      ).text;
    }

    test('the test-writer brief inlines the exemplar and harness section; '
        "the implementer's inlines neither", () {
      f
        ..write('docs/guides/testing.md', guide)
        ..write(exemplar, 'void main() { /* EXEMPLAR-BODY */ }\n');
      final String writer = brief(
        'test-writer',
        extra: 'exemplar: $exemplar\n',
      );
      expect(
        writer,
        contains('Exemplar test (copy its harness, not its cases)'),
      );
      expect(writer, contains('EXEMPLAR-BODY'));
      expect(writer, contains('HARNESS-RULE'));
      expect(writer, isNot(contains('OTHER')));
      final String implementer = brief(
        'implementer',
        extra: 'exemplar: $exemplar\n',
      );
      expect(implementer, isNot(contains('EXEMPLAR-BODY')));
      expect(implementer, isNot(contains('HARNESS-RULE')));
    });

    test('a step without an exemplar adds no exemplar section', () {
      f.write('docs/guides/testing.md', guide);
      final String writer = brief('test-writer');
      expect(writer, isNot(contains('Exemplar test')));
      expect(writer, contains('HARNESS-RULE'));
    });

    test('a tdd none or characterize step gets no harness section', () {
      f.write('docs/guides/testing.md', guide);
      expect(
        brief('test-writer', tdd: 'none'),
        isNot(contains('HARNESS-RULE')),
      );
    });

    test('lessonsFor returns the newest max entries, newest first', () {
      lessons('implementer', <String>[
        line('2026-10-01', 'layout', 'old'),
        line('2026-10-03', 'layout', 'newest'),
        line('2026-10-02', 'layout', 'middle'),
      ]);
      final List<String> out = lessonsFor(
        f.ws,
        role('implementer'),
        tags: <String>{'layout'},
        max: 2,
      ).split('\n');
      expect(out, hasLength(2));
      expect(out.first, contains('newest'));
      expect(out.last, contains('middle'));
    });

    test('lessonsFor keeps the later line of a date, and filters by tag with '
        'untagged lines as general', () {
      lessons('implementer', <String>[
        line('2026-10-02', 'layout', 'first'),
        line('2026-10-02', 'layout', 'second'),
        line('2026-10-02', 'harness', 'wrong tag'),
        line('2026-10-02', '', 'untagged'),
        line('2026-10-02', 'general', 'tagged general'),
      ]);
      final String out = lessonsFor(
        f.ws,
        role('implementer'),
        tags: <String>{'layout'},
        max: 8,
      );
      expect(out, isNot(contains('wrong tag')));
      expect(out, contains('untagged'));
      expect(out, contains('tagged general'));
      expect(out.indexOf('second'), lessThan(out.indexOf('first')));
    });

    test('lessonsFor is empty for a role with no lessons file', () {
      expect(
        lessonsFor(f.ws, role('scribe'), tags: <String>{'general'}, max: 8),
        isEmpty,
      );
      expect(
        lessonsFor(f.ws, role('implementer'), tags: <String>{'layout'}, max: 8),
        isEmpty,
      );
    });

    test('lessonTags decides the tags of each brief in code', () {
      expect(lessonTags(role('test-writer'), tdd: 'strict'), <String>{
        'assertions',
        'async',
      });
      expect(lessonTags(role('test-writer'), tdd: 'behaviour'), <String>{
        'assertions',
        'async',
        'harness',
      });
      for (final String name in <String>[
        'implementer',
        'lint-fixer',
        'fixer',
      ]) {
        expect(lessonTags(role(name)), <String>{
          'layout',
          'scope',
          'docs',
        }, reason: name);
      }
      for (final String name in <String>[
        'spec-reviewer',
        'quality-reviewer',
        'skeptic',
        'arbiter',
      ]) {
        expect(lessonTags(role(name)), <String>{
          'assertions',
          'scope',
          'docs',
        }, reason: name);
      }
    });

    test('a brief for a strict step carries no harness lesson; a behaviour '
        'step does', () {
      lessons('test-writer', <String>[
        line('2026-10-02', 'harness', 'HARNESS-LESSON'),
        line('2026-10-02', 'assertions', 'ASSERT-LESSON'),
        line('2026-10-02', 'layout', 'LAYOUT-LESSON'),
      ]);
      final String strict = brief('test-writer', tdd: 'strict');
      expect(strict, contains('ASSERT-LESSON'));
      expect(strict, isNot(contains('HARNESS-LESSON')));
      expect(strict, isNot(contains('LAYOUT-LESSON')));
      expect(brief('test-writer'), contains('HARNESS-LESSON'));
    });

    test('a brief carries at most lessons_max lessons', () {
      f.write('tool/agentctl/config.yaml', 'budgets:\n  lessons_max: 2\n');
      lessons('implementer', <String>[
        for (int i = 1; i <= 4; i++) line('2026-10-0$i', 'layout', 'L$i'),
      ]);
      final String out = brief('implementer');
      expect(out, contains('L4'));
      expect(out, contains('L3'));
      expect(out, isNot(contains('L2')));
    });
  });

  test('plan-check reports a forbid pattern that does not compile', () async {
    final Fixture f = await Fixture.create();
    addTearDown(f.dispose);
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01', extra: 'forbid: ["(unclosed"]\n'),
    );
    final String issues = planIssuesOf(f).join('\n');
    expect(issues, contains('does not compile'));
  });

  test('plan-check checks forbid_tests like forbid', () async {
    final Fixture f = await Fixture.create();
    addTearDown(f.dispose);
    String issues(String extra) {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', extra: extra),
      );
      return planIssuesOf(f).join('\n');
    }

    expect(issues('forbid_tests: ["Colors\\\\."]\n'), isEmpty);
    expect(issues('forbid_tests: ["(unclosed"]\n'), contains('forbid_tests'));
    expect(issues('forbid_tests: "x"\n'), contains('forbid_tests must be'));
  });

  group('goldens and benchmarks', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    test('plan-check requires goldens and bench files in their places', () {
      f
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile(
            id: '01-01',
            extra:
                'goldens: [packages/demo/test/tile_golden_test.dart, '
                'packages/demo/test/goldens/tile_test.dart]\n'
                'bench: [packages/demo/benchmark/sort_benchmark.dart]\n',
          ),
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-02-b.md',
          stepFile(
            id: '01-02',
            tdd: 'none',
            extra: 'goldens: [packages/demo/test/goldens/a_golden_test.dart]\n',
          ),
        );
      final String issues = planIssuesOf(f).join('\n');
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
      ).replaceFirst(RegExp(r'^verify: .*$', multiLine: true), 'verify: $verify');
      f
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          step('01-01', '["cd packages/demo && flutter test --no-pub"]'),
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-02-b.md',
          step(
            '01-02',
            '["cd packages/demo && flutter test --no-pub --exclude-tags golden", '
                '"cd packages/demo && flutter test --no-pub -x golden", '
                '"cd packages/demo && flutter test --no-pub test/src", '
                '"cd packages/demo && flutter test test/goldens"]',
          ),
        );
      String issues = planIssuesOf(f).join('\n');
      expect(
        issues,
        contains(
          '01-01-a.md: verify "cd packages/demo && flutter test --no-pub" '
          'runs the declared goldens',
        ),
      );
      expect(
        RegExp('01-02-b.md: verify "[^"]*" runs the declared goldens')
            .allMatches(issues)
            .map((RegExpMatch m) => m[0]),
        hasLength(1),
      );
      expect(
        issues,
        contains('"cd packages/demo && flutter test test/goldens"'),
      );

      f
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          step(
            '01-01',
            '["cd packages/demo && flutter test --no-pub"]',
            runner: 'runner: human\n',
          ),
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-02-b.md',
          step(
            '01-02',
            '["cd packages/demo && flutter test --no-pub"]',
            runner: 'runner: human\n',
          ),
        );
      issues = planIssuesOf(f).join('\n');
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
        <String>{
          'packages/demo/test/goldens/w/ci/tile.png',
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
      final String stdout = <String>[
        r'{"type":"print","message":"BENCH {\"name\":\"sort\",\"us\":120.5}"}',
        '{"type":"print","message":"unrelated"}',
        'not json',
      ].join('\n');
      expect(parseBenchmarks(stdout), <String, BenchMetrics>{
        'sort': <String, double>{'us': 120.5},
      });
      final String report = benchReport(<String, Object?>{
        'rows': <Map<String, Object>>[
          <String, Object>{
            'package': 'packages/demo',
            'name': 'sort',
            'baseline_us': 100,
            'us': 120.5,
            'delta_percent': 21,
          },
          <String, Object>{'package': 'packages/demo', 'name': 'new', 'us': 3},
        ],
        'failed': <String>['packages/other'],
      });
      expect(
        report,
        contains('| packages/demo | sort | 100.0 | 120.5 | 21 % | — | — |'),
      );
      expect(report, contains('| new | — | 3.0 | new | — | — |'));
      expect(report, contains('failed to run in: packages/other'));
      expect(benchReport(null), contains('not run yet'));
    });
  });

  group('ledger', () {
    late Directory dir;
    late Ledger ledger;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('agentctl_ledger_');
      ledger = Ledger(
        '${dir.path}/chain-01.jsonl',
        files: const IoFileStore(),
        clock: const SystemClock(),
      );
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('read skips a half-written last line and counts it', () {
      ledger
        ..record(
          LedgerRow.fromJson(<String, Object?>{'kind': 'sleep', 'seconds': 5}),
        )
        ..record(
          LedgerRow.fromJson(<String, Object?>{'kind': 'sleep', 'seconds': 7}),
        );
      File(ledger.path).writeAsStringSync(
        '{"kind":"agent","key":"01-01/',
        mode: FileMode.append,
      );
      expect(ledger.read().map((Map<String, Object?> r) => r['seconds']), <int>[
        5,
        7,
      ]);
      expect(ledger.skippedLines, 1);
      expect(ledger.sleptSeconds, 12);
    });

    test('read skips a line of the wrong shape', () {
      ledger.record(
        LedgerRow.fromJson(<String, Object?>{'kind': 'sleep', 'seconds': 5}),
      );
      File(ledger.path).writeAsStringSync('[1]\n', mode: FileMode.append);
      expect(ledger.read(), hasLength(1));
      expect(ledger.skippedLines, 1);
    });

    test('a ledger that is whole skips nothing', () {
      ledger
        ..record(
          LedgerRow.fromJson(<String, Object?>{'kind': 'sleep', 'seconds': 5}),
        )
        ..read();
      expect(ledger.skippedLines, 0);
    });
  });

  group('chain helpers', () {
    test('the token budget is null without a history file', () {
      expect(
        BudgetGuard.tokenBudget(
          '/nonexistent/history.jsonl',
          files: const IoFileStore(),
        ),
        isNull,
      );
    });

    test('a newer pubspec of any workspace member makes deps stale', () async {
      final Fixture f = await Fixture.create();
      addTearDown(f.dispose);
      f
        ..write('pubspec.yaml', 'name: root\nworkspace:\n  - tool/agentctl\n')
        ..write('tool/agentctl/pubspec.yaml', 'name: agentctl\n');
      final File config = File(f.ws.abs('.dart_tool/package_config.json'))
        ..createSync(recursive: true)
        ..writeAsStringSync('{}');
      final File lock = File(f.ws.abs('pubspec.lock'))..writeAsStringSync('');
      final DateTime past = DateTime.now().subtract(const Duration(minutes: 1));
      config.setLastModifiedSync(past);
      lock.setLastModifiedSync(past);
      for (final String spec in <String>[
        'pubspec.yaml',
        'packages/demo/pubspec.yaml',
        'apps/smriti/pubspec.yaml',
      ]) {
        File(f.ws.abs(spec)).setLastModifiedSync(past);
      }
      expect(dependenciesStale(f.ws), isTrue);
      markResolved(f.ws, clock: const SystemClock());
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

  group('the context floor', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    const String stepPath = 'docs/specs/topic/chains/01-first/01-01-a.md';
    const String testFile = 'packages/demo/test/answer_01_01_test.dart';

    StepBrief brief(
      String roleName, {
      Map<String, String> fields = const <String, String>{},
    }) {
      f.write(stepPath, stepFile2(fields: fields));
      final Plan plan = Plan.load(f.ws, 'topic');
      return stepContext(
        f.ws,
        plan,
        plan.step('01-01'),
        role(roleName),
        budgets: budgetsOf(f),
      );
    }

    List<String> abs(List<String> rel) => <String>[
      for (final String r in rel) f.ws.abs(r),
    ];

    test("the implementer's list is the step file and its frozen tests", () {
      f.write(testFile, 'void main() {}\n');
      final StepBrief b = brief('implementer');
      expect(b.inlined, orderedEquals(abs(<String>[stepPath, testFile])));
    });

    test('a test file that does not exist yet is not listed', () {
      expect(brief('implementer').inlined, abs(<String>[stepPath]));
    });

    test("the test-writer's list holds no test file", () {
      f.write(testFile, 'void main() {}\n');
      expect(brief('test-writer').inlined, abs(<String>[stepPath]));
    });

    test('an exemplar the test-writer may edit is not listed', () {
      f.write('packages/demo/test/shape_test.dart', 'void main() {}\n');
      final StepBrief b = brief(
        'test-writer',
        fields: <String, String>{
          'exemplar': 'packages/demo/test/shape_test.dart',
        },
      );
      expect(b.inlined, abs(<String>[stepPath]));
    });

    test('a whole docs file of read: is listed; a section, or a file the '
        'role may edit, is not', () {
      f.write('docs/guides/g.md', '# G\n\n## Part\n\nthe part\n');
      final StepBrief b = brief(
        'implementer',
        fields: <String, String>{
          'read':
              '["docs/guides/g.md", "docs/guides/g.md#Part", '
              '"packages/demo/pubspec.yaml"]',
        },
      );
      expect(b.inlined, abs(<String>[stepPath, 'docs/guides/g.md']));
    });

    test('a linked note is listed', () {
      f.write('docs/specs/topic/notes/alpha.md', '# Alpha\n\nbody\n');
      final StepBrief b = brief('implementer');
      f.write(stepPath, '${stepFile2()}\nSee [[specs/topic/notes/alpha]].\n');
      final Plan plan = Plan.load(f.ws, 'topic');
      final StepBrief withNote = stepContext(
        f.ws,
        plan,
        plan.step('01-01'),
        role('implementer'),
        budgets: budgetsOf(f),
      );
      expect(
        b.inlined,
        isNot(contains(f.ws.abs('docs/specs/topic/notes/alpha.md'))),
      );
      expect(
        withNote.inlined,
        contains(f.ws.abs('docs/specs/topic/notes/alpha.md')),
      );
    });

    test('every role gets the Read hook, from the tooling snapshot', () {
      const SandboxLayout layout = SandboxLayout(
        worktree: '/w/wt',
        gitCommonDir: '/w/.git',
        sdk: '/sdk',
        home: '/h',
      );
      for (final Role r in roles.values) {
        final List<dynamic> pre =
            (agentSettings(
                      layout,
                      r,
                      tooling: '/state/tooling',
                      files: const IoFileStore(),
                    )['hooks']!
                    as Map<String, Object?>)['PreToolUse']!
                as List<Object?>;
        final Map<String, Object?> read = pre
            .cast<Map<String, Object?>>()
            .singleWhere(
              (Map<String, Object?> m) => m['matcher'] == 'Read',
              orElse: () => fail('${r.name} has no Read hook'),
            );
        expect(
          ((read['hooks']! as List<Object?>).single!
              as Map<String, Object?>)['command'],
          '"/state/tooling/pre_read.sh"',
        );
      }
    });

    test('the hook is in the tooling snapshot', () {
      expect(trustedHooks, contains('pre_read.sh'));
    });

    test("a brief's inlined list sits beside it", () {
      final StatePaths paths = StatePaths(
        '/state/t',
        files: const IoFileStore(),
      );
      expect(paths.inlined('abc'), '/state/t/briefs/abc.inlined');
    });

    group('capDiff', () {
      String file(String name, int size) =>
          'diff --git a/$name b/$name\n${'+x' * (size ~/ 2)}\n';

      test('a diff under the cap is whole', () {
        final String d = file('a.dart', 100);
        final ({List<String> cut, String text}) c = capDiff(d, 500);
        expect(c.text, d);
        expect(c.cut, isEmpty);
      });

      test('whole files are kept and the rest are named', () {
        final String d =
            file('a.dart', 100) + file('b.dart', 100) + file('c.dart', 100);
        final ({List<String> cut, String text}) c = capDiff(d, 3 * 100 - 40);
        expect(c.text, contains('a/a.dart'));
        expect(c.text, contains('a/b.dart'));
        expect(c.text, isNot(contains('c.dart')));
        expect(c.cut, <String>['c.dart']);
      });

      test('one file over the cap is cut and named', () {
        final ({List<String> cut, String text}) c = capDiff(
          file('big.dart', 1000),
          200,
        );
        expect(c.text.length, lessThanOrEqualTo(200));
        expect(c.cut, <String>['big.dart']);
      });
    });
  });

  group('agent changes and commit scope under self hosting', () {
    late Fixture f;
    setUp(() async => f = await Fixture.create());
    tearDown(() => f.dispose());

    const String tracked = 'tool/agentctl/lib/src/thing.dart';
    const String fresh = 'tool/agentctl/lib/src/fresh.dart';

    Future<List<String>> changed({required bool selfHosting}) async {
      f
        ..write(
          'docs/specs/topic/requirements.md',
          '---\nstatus: Draft\n'
              '${selfHosting ? 'self_hosting: true\n' : ''}---\n# Topic\n',
        )
        ..write(tracked, 'int thing() => 1;\n');
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'base']);
      f
        ..write(tracked, 'int thing() => 2;\n')
        ..write(fresh, 'int fresh() => 1;\n');
      final StepContext ctx = await StepContext.load(
        f.ws,
        'topic',
        '01-01',
        git: GitRepository(f.ws, InfraRetry(clock: const SystemClock())),
      );
      return <String>[for (final Change c in await ctx.agentChanges()) c.path];
    }

    test('agentChanges under the flag includes a modified tool/agentctl file '
        '(A13)', () async {
      expect(await changed(selfHosting: true), contains(tracked));
    });

    test('agentChanges under the flag includes an untracked tool/agentctl '
        'file (A13)', () async {
      expect(await changed(selfHosting: true), contains(fresh));
    });

    test('(guard) agentChanges without the flag drops tool/agentctl files '
        '(A28)', () async {
      final List<String> paths = await changed(selfHosting: false);
      expect(paths, isNot(contains(tracked)));
      expect(paths, isNot(contains(fresh)));
    });

    test('inAnyPackage with selfHosting accepts tool/agentctl paths and not '
        'tool/setup (A13)', () {
      expect(
        inAnyPackage('tool/agentctl/lib/a.dart', selfHosting: true),
        isTrue,
      );
      expect(inAnyPackage('tool/setup/a.sh', selfHosting: true), isFalse);
      expect(inAnyPackage('tool/agentctl/lib/a.dart'), isFalse);
      expect(inAnyPackage('packages/demo/lib/a.dart'), isTrue);
    });
  });
}
