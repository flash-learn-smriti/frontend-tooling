import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/stream_event.dart';
import 'package:test/test.dart';

void main() {
  test('an init line yields its tools, agents, skills and slash commands '
      '(A5)', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'system',
      'subtype': 'init',
      'tools': <String>['Read', 'mcp__x__y'],
      'agents': <String>['general'],
      'skills': <String>['s1', 's2'],
      'slash_commands': <String>['compact'],
    });
    expect(
      StreamEvent.fromLine(line),
      const StreamEvent.init(
        tools: <String>['Read', 'mcp__x__y'],
        agents: <String>['general'],
        skills: <String>['s1', 's2'],
        slashCommands: <String>['compact'],
      ),
    );
  });

  test('an assistant line yields its message id, usage and tool uses '
      '(A5)', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'assistant',
      'message': <String, Object>{
        'id': 'msg_1',
        'usage': <String, int>{
          'input_tokens': 3,
          'output_tokens': 5,
          'cache_read_input_tokens': 7,
          'cache_creation_input_tokens': 11,
        },
        'content': <Map<String, Object>>[
          <String, String>{'type': 'text', 'text': 'hi'},
          <String, Object>{
            'type': 'tool_use',
            'name': 'Read',
            'input': <String, String>{'file_path': 'a.dart'},
          },
        ],
      },
    });
    final StreamEvent? event = StreamEvent.fromLine(line);
    expect(
      event,
      isA<AssistantEvent>().having(
        (AssistantEvent e) => e.messageId,
        'messageId',
        'msg_1',
      ),
    );
    final AssistantEvent assistant = event! as AssistantEvent;
    expect(assistant.messageId, 'msg_1');
    expect(assistant.usage.input, 3);
    expect(assistant.usage.output, 5);
    expect(assistant.usage.cacheRead, 7);
    expect(assistant.usage.cacheWrite, 11);
    expect(assistant.toolUses, hasLength(1));
    expect(assistant.toolUses.single.name, 'Read');
    expect(assistant.toolUses.single.input, <String, String>{
      'file_path': 'a.dart',
    });
  });

  test('a rejected rate_limit_event yields its status and reset time '
      '(A5)', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'rate_limit_event',
      'rate_limit_info': <String, Object>{
        'status': 'rejected',
        'resetsAt': 1760000000,
      },
    });
    expect(
      StreamEvent.fromLine(line),
      StreamEvent.rateLimit(
        status: 'rejected',
        resetsAt: DateTime.fromMillisecondsSinceEpoch(1760000000 * 1000),
      ),
    );
  });

  test('a result line keeps the whole map (A5)', () {
    final Map<String, Object?> map = <String, Object?>{
      'type': 'result',
      'subtype': 'success',
      'structured_output': <String, int>{'a': 1},
      'usage': <String, int>{'input_tokens': 1},
    };
    expect(StreamEvent.fromLine(jsonEncode(map)), StreamEvent.result(map));
  });

  test('a compact_boundary line yields its trigger and pre-compaction '
      'tokens', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'system',
      'subtype': 'compact_boundary',
      'compact_metadata': <String, Object>{
        'trigger': 'auto',
        'pre_tokens': 150000,
      },
    });
    expect(
      StreamEvent.fromLine(line),
      const StreamEvent.compactBoundary(trigger: 'auto', preTokens: 150000),
    );
  });

  test('a line that is not JSON or not an object yields null (A5)', () {
    expect(StreamEvent.fromLine('garbage'), isNull);
    expect(StreamEvent.fromLine('{not json'), isNull);
    expect(StreamEvent.fromLine('[1, 2]'), isNull);
    expect(StreamEvent.fromLine(''), isNull);
  });

  test('an init line without its lists has empty lists (A5)', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'system',
      'subtype': 'init',
    });
    expect(
      StreamEvent.fromLine(line),
      const StreamEvent.init(
        tools: <String>[],
        agents: <String>[],
        skills: <String>[],
        slashCommands: <String>[],
      ),
    );
  });

  test(
    'an unknown system subtype and an unknown type are other events (A5)',
    () {
      expect(
        StreamEvent.fromLine(
          jsonEncode(<String, Object>{'type': 'system', 'subtype': 'status'}),
        ),
        const StreamEvent.other('system'),
      );
      expect(
        StreamEvent.fromLine(jsonEncode(<String, Object>{'type': 'user'})),
        const StreamEvent.other('user'),
      );
    },
  );

  test('a line with no type is an other event named null (A5)', () {
    expect(StreamEvent.fromLine('{"x":1}'), const StreamEvent.other('null'));
  });

  test(
    'a compact_boundary without metadata has no trigger or token count (A5)',
    () {
      final String line = jsonEncode(<String, Object>{
        'type': 'system',
        'subtype': 'compact_boundary',
      });
      expect(StreamEvent.fromLine(line), const StreamEvent.compactBoundary());
    },
  );

  test('a rate_limit_event without info is an other event (A5)', () {
    expect(
      StreamEvent.fromLine(
        jsonEncode(<String, Object>{'type': 'rate_limit_event'}),
      ),
      const StreamEvent.other('rate_limit_event'),
    );
  });

  test('a rate_limit_event without a reset time has a null resetsAt (A5)', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'rate_limit_event',
      'rate_limit_info': <String, Object>{'status': 'allowed'},
    });
    expect(
      StreamEvent.fromLine(line),
      const StreamEvent.rateLimit(status: 'allowed'),
    );
  });

  test('an assistant line without a message is an other event (A5)', () {
    expect(
      StreamEvent.fromLine(jsonEncode(<String, Object>{'type': 'assistant'})),
      const StreamEvent.other('assistant'),
    );
  });

  test(
    'an assistant message without usage counts zero and has no ids (A5)',
    () {
      final String line = jsonEncode(<String, Object>{
        'type': 'assistant',
        'message': <String, Object>{'content': <Object>[]},
      });
      final AssistantEvent event =
          StreamEvent.fromLine(line)! as AssistantEvent;
      expect(event.messageId, '');
      expect(event.model, '');
      expect(event.cacheWrite1h, 0);
      expect(event.usage.input, 0);
      expect(event.usage.output, 0);
      expect(event.usage.cacheRead, 0);
      expect(event.usage.cacheWrite, 0);
      expect(event.toolUses, isEmpty);
    },
  );

  test('the one-hour cache write is read from cache_creation (A5)', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'assistant',
      'message': <String, Object>{
        'model': 'claude-x',
        'usage': <String, Object>{
          'input_tokens': 1,
          'cache_creation': <String, int>{
            'ephemeral_1h_input_tokens': 4,
            'ephemeral_5m_input_tokens': 9,
          },
        },
      },
    });
    final AssistantEvent event = StreamEvent.fromLine(line)! as AssistantEvent;
    expect(event.cacheWrite1h, 4);
    expect(event.model, 'claude-x');
    expect(event.usage.input, 1);
  });

  test('only tool_use blocks are tool uses, in order, and a missing input is empty (A5)', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'assistant',
      'message': <String, Object>{
        'content': <Map<String, Object>>[
          <String, Object>{'type': 'tool_use', 'name': 'Bash'},
          <String, String>{'type': 'text', 'text': 'x'},
          <String, Object>{
            'type': 'tool_use',
            'name': 'Edit',
            'input': <String, String>{'file_path': 'b'},
          },
        ],
      },
    });
    final AssistantEvent event = StreamEvent.fromLine(line)! as AssistantEvent;
    expect(
      event.toolUses
          .map((({String name, Map<String, Object?> input}) u) => u.name)
          .toList(),
      <String>['Bash', 'Edit'],
    );
    expect(event.toolUses.first.input, <String, Object?>{});
    expect(event.toolUses.last.input, <String, Object?>{'file_path': 'b'});
  });

  test('non-list content gives no tool uses (A5)', () {
    final String line = jsonEncode(<String, Object>{
      'type': 'assistant',
      'message': <String, Object>{'content': 'text'},
    });
    final AssistantEvent event = StreamEvent.fromLine(line)! as AssistantEvent;
    expect(event.toolUses, isEmpty);
  });
}
