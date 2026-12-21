import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/stream_parser.dart';
import 'package:agentctl/src/agents/presentation/probe_context.dart';
import 'package:test/test.dart';

List<String> transcript({
  required int context,
  required List<String> tools,
  List<String> agents = const <String>[],
  List<String> skills = const <String>[],
  List<String> slashCommands = const <String>[],
  String answer = 'none',
}) => <String>[
  for (final Map<String, Object> e in <Map<String, Object>>[
    <String, Object>{
      'type': 'system',
      'subtype': 'init',
      'tools': tools,
      'agents': agents,
      'skills': skills,
      'slash_commands': slashCommands,
    },
    <String, Object>{
      'type': 'assistant',
      'message': <String, Object>{
        'id': 'm1',
        'content': <Map<String, String>>[
          <String, String>{'type': 'text', 'text': answer},
        ],
        'usage': <String, int>{
          'input_tokens': 10,
          'output_tokens': 5,
          'cache_read_input_tokens': 0,
          'cache_creation_input_tokens': context - 10,
        },
      },
    },
    <String, Object>{
      'type': 'result',
      'subtype': 'success',
      'result': answer,
      'usage': <String, int>{'input_tokens': 10, 'output_tokens': 5},
    },
  ])
    jsonEncode(e),
];

void main() {
  group('StreamParser', () {
    test("keeps the init event's agents, skills and slash commands", () {
      final StreamParser parser = StreamParser('s');
      transcript(
        context: 100,
        tools: <String>['Read', 'Bash'],
        agents: <String>['Explore', 'Plan', 'general-purpose'],
        skills: <String>['init'],
        slashCommands: <String>['clear', 'compact'],
      ).forEach(parser.add);
      expect(parser.initTools, <String>['Read', 'Bash']);
      expect(parser.initAgents, <String>['Explore', 'Plan', 'general-purpose']);
      expect(parser.initSkills, <String>['init']);
      expect(parser.initSlashCommands, <String>['clear', 'compact']);
    });

    test('reports a tool call with its root-relative path', () {
      final List<String> events = <String>[];
      StreamParser('s', onEvent: events.add, root: '/w').add(
        jsonEncode(<String, Object>{
          'type': 'assistant',
          'message': <String, Object>{
            'id': 'm1',
            'content': <Map<String, Object>>[
              <String, Object>{
                'type': 'tool_use',
                'name': 'Edit',
                'input': <String, String>{'file_path': '/w/lib/a.dart'},
              },
            ],
          },
        }),
      );
      expect(events, <String>['Edit lib/a.dart']);
    });

    test('an init event without them leaves the lists empty', () {
      final StreamParser parser = StreamParser('s')
        ..add(
          jsonEncode(<String, Object>{
            'type': 'system',
            'subtype': 'init',
            'tools': <String>[],
          }),
        );
      expect(parser.initAgents, isEmpty);
      expect(parser.initSkills, isEmpty);
      expect(parser.initSlashCommands, isEmpty);
    });
  });

  group('AgentSpec', () {
    AgentSpec spec({String settingSources = 'project'}) => AgentSpec(
      role: 'r',
      model: 'm',
      effort: 'low',
      maxTurns: 1,
      sessionId: 's',
      prompt: 'p',
      systemPrompt: 'sys',
      settingsFile: '/settings.json',
      settingSources: settingSources,
    );

    List<String> args(AgentSpec s) => s.args();

    test('reads the project settings unless told otherwise', () {
      final List<String> a = args(spec());
      expect(a[a.indexOf('--setting-sources') + 1], 'project');
    });

    test('an empty setting source is passed as the empty value', () {
      final List<String> a = args(spec(settingSources: ''));
      expect(a[a.indexOf('--setting-sources') + 1], '');
    });

    test('copyWith keeps it', () {
      final List<String> a = args(
        spec(settingSources: '').copyWith(sessionId: 'other'),
      );
      expect(a[a.indexOf('--setting-sources') + 1], '');
    });
  });

  group('probe-context', () {
    final List<ProbeResult> results = <ProbeResult>[
      probeResult(
        'append',
        transcript(
          context: 11100,
          tools: <String>['Read', 'Bash', 'Edit'],
          agents: <String>['Explore', 'Plan'],
          skills: <String>['init', 'simplify'],
          answer: '# AGENTS.md',
        ),
      ),
      probeResult(
        'replace',
        transcript(
          context: 6200,
          tools: <String>['Read', 'Bash', 'Edit'],
          agents: <String>['Explore'],
          answer: '# AGENTS.md',
        ),
      ),
      probeResult(
        'replace-nosettings',
        transcript(context: 4100, tools: <String>['Read', 'Bash']),
      ),
    ];

    test("reads each transcript's first context and init counts", () {
      expect(
        <(String, int, int, int, int)>[
          for (final ProbeResult r in results)
            (r.variant, r.firstContext, r.tools, r.agents, r.skills),
        ],
        <(String, int, int, int, int)>[
          ('append', 11100, 3, 2, 2),
          ('replace', 6200, 3, 1, 0),
          ('replace-nosettings', 4100, 2, 0, 0),
        ],
      );
    });

    test('CLAUDE.md counts as loaded when the agent names a heading', () {
      expect(
        <bool>[for (final ProbeResult r in results) r.instructionsLoaded],
        <bool>[true, true, false],
      );
    });

    test('the table has a row per variant with every number', () {
      final List<String> lines = probeTable(results).split('\n');
      expect(lines.first, contains('variant'));
      expect(lines.first, contains('first context'));
      expect(lines.where((String l) => l.contains('append')), hasLength(1));
      final String replace = lines.singleWhere(
        (String l) => l.contains('replace ') && !l.contains('nosettings'),
      );
      expect(replace, contains('6200'));
      final String bare = lines.singleWhere(
        (String l) => l.contains('replace-nosettings'),
      );
      expect(bare, contains('4100'));
      expect(bare, contains('no'));
    });

    test('a transcript with no assistant call reads as zero context', () {
      final ProbeResult r = probeResult('append', const <String>[]);
      expect(r.firstContext, 0);
      expect(r.instructionsLoaded, isFalse);
    });

    test('the variants are the three the spec names', () {
      expect(probeVariants, <String>[
        'append',
        'replace',
        'replace-nosettings',
      ]);
    });
  });
}
