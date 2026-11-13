import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/stream_parser.dart';
import 'package:agentctl/src/agents/presentation/probe_context.dart';
import 'package:test/test.dart';

/// The lines of a one-turn `claude -p` transcript: the `init` event, one
/// assistant call whose context is [context] tokens, and the result.
List<String> transcript({
  required int context,
  required List<String> tools,
  List<String> agents = const [],
  List<String> skills = const [],
  List<String> slashCommands = const [],
  String answer = 'none',
}) => [
  for (final e in [
    {
      'type': 'system',
      'subtype': 'init',
      'tools': tools,
      'agents': agents,
      'skills': skills,
      'slash_commands': slashCommands,
    },
    {
      'type': 'assistant',
      'message': {
        'id': 'm1',
        'content': [
          {'type': 'text', 'text': answer},
        ],
        'usage': {
          'input_tokens': 10,
          'output_tokens': 5,
          'cache_read_input_tokens': 0,
          'cache_creation_input_tokens': context - 10,
        },
      },
    },
    {
      'type': 'result',
      'subtype': 'success',
      'result': answer,
      'usage': {'input_tokens': 10, 'output_tokens': 5},
    },
  ])
    jsonEncode(e),
];

void main() {
  group('StreamParser', () {
    test('keeps the init event\'s agents, skills and slash commands', () {
      final parser = StreamParser('s');
      transcript(
        context: 100,
        tools: ['Read', 'Bash'],
        agents: ['Explore', 'Plan', 'general-purpose'],
        skills: ['init'],
        slashCommands: ['clear', 'compact'],
      ).forEach(parser.add);
      expect(parser.initTools, ['Read', 'Bash']);
      expect(parser.initAgents, ['Explore', 'Plan', 'general-purpose']);
      expect(parser.initSkills, ['init']);
      expect(parser.initSlashCommands, ['clear', 'compact']);
    });

    test('reports a tool call with its root-relative path', () {
      final events = <String>[];
      StreamParser('s', onEvent: events.add, root: '/w').add(
        jsonEncode({
          'type': 'assistant',
          'message': {
            'id': 'm1',
            'content': [
              {
                'type': 'tool_use',
                'name': 'Edit',
                'input': {'file_path': '/w/lib/a.dart'},
              },
            ],
          },
        }),
      );
      expect(events, ['Edit lib/a.dart']);
    });

    test('an init event without them leaves the lists empty', () {
      final parser = StreamParser('s')
        ..add(
          jsonEncode({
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
      final a = args(spec());
      expect(a[a.indexOf('--setting-sources') + 1], 'project');
    });

    test('an empty setting source is passed as the empty value', () {
      final a = args(spec(settingSources: ''));
      expect(a[a.indexOf('--setting-sources') + 1], '');
    });

    test('copyWith keeps it', () {
      final a = args(spec(settingSources: '').copyWith(sessionId: 'other'));
      expect(a[a.indexOf('--setting-sources') + 1], '');
    });
  });

  group('probe-context', () {
    final results = [
      probeResult(
        'append',
        transcript(
          context: 11100,
          tools: ['Read', 'Bash', 'Edit'],
          agents: ['Explore', 'Plan'],
          skills: ['init', 'simplify'],
          answer: '# AGENTS.md',
        ),
      ),
      probeResult(
        'replace',
        transcript(
          context: 6200,
          tools: ['Read', 'Bash', 'Edit'],
          agents: ['Explore'],
          answer: '# AGENTS.md',
        ),
      ),
      probeResult(
        'replace-nosettings',
        transcript(context: 4100, tools: ['Read', 'Bash'], answer: 'none'),
      ),
    ];

    test('reads each transcript\'s first context and init counts', () {
      expect(
        [
          for (final r in results)
            (r.variant, r.firstContext, r.tools, r.agents, r.skills),
        ],
        [
          ('append', 11100, 3, 2, 2),
          ('replace', 6200, 3, 1, 0),
          ('replace-nosettings', 4100, 2, 0, 0),
        ],
      );
    });

    test('CLAUDE.md counts as loaded when the agent names a heading', () {
      expect(
        [for (final r in results) r.instructionsLoaded],
        [true, true, false],
      );
    });

    test('the table has a row per variant with every number', () {
      final lines = probeTable(results).split('\n');
      expect(lines.first, contains('variant'));
      expect(lines.first, contains('first context'));
      expect(lines.where((l) => l.contains('append')), hasLength(1));
      final replace = lines.singleWhere(
        (l) => l.contains('replace ') && !l.contains('nosettings'),
      );
      expect(replace, contains('6200'));
      final bare = lines.singleWhere((l) => l.contains('replace-nosettings'));
      expect(bare, contains('4100'));
      expect(bare, contains('no'));
    });

    test('a transcript with no assistant call reads as zero context', () {
      final r = probeResult('append', const []);
      expect(r.firstContext, 0);
      expect(r.instructionsLoaded, isFalse);
    });

    test('the variants are the three the spec names', () {
      expect(probeVariants, ['append', 'replace', 'replace-nosettings']);
    });
  });
}
