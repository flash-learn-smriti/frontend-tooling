import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/stream_event.dart';
import 'package:test/test.dart';

void main() {
  test('an init line yields its tools, agents, skills and slash commands '
      '(A5)', () {
    final line = jsonEncode({
      'type': 'system',
      'subtype': 'init',
      'tools': ['Read', 'mcp__x__y'],
      'agents': ['general'],
      'skills': ['s1', 's2'],
      'slash_commands': ['compact'],
    });
    expect(
      StreamEvent.fromLine(line),
      const StreamEvent.init(
        tools: ['Read', 'mcp__x__y'],
        agents: ['general'],
        skills: ['s1', 's2'],
        slashCommands: ['compact'],
      ),
    );
  });

  test('an assistant line yields its message id, usage and tool uses '
      '(A5)', () {
    final line = jsonEncode({
      'type': 'assistant',
      'message': {
        'id': 'msg_1',
        'usage': {
          'input_tokens': 3,
          'output_tokens': 5,
          'cache_read_input_tokens': 7,
          'cache_creation_input_tokens': 11,
        },
        'content': [
          {'type': 'text', 'text': 'hi'},
          {
            'type': 'tool_use',
            'name': 'Read',
            'input': {'file_path': 'a.dart'},
          },
        ],
      },
    });
    final event = StreamEvent.fromLine(line);
    expect(event, isA<AssistantEvent>());
    final assistant = event! as AssistantEvent;
    expect(assistant.messageId, 'msg_1');
    expect(assistant.usage.input, 3);
    expect(assistant.usage.output, 5);
    expect(assistant.usage.cacheRead, 7);
    expect(assistant.usage.cacheWrite, 11);
    expect(assistant.toolUses, hasLength(1));
    expect(assistant.toolUses.single.name, 'Read');
    expect(assistant.toolUses.single.input, {'file_path': 'a.dart'});
  });

  test('a rejected rate_limit_event yields its status and reset time '
      '(A5)', () {
    final line = jsonEncode({
      'type': 'rate_limit_event',
      'rate_limit_info': {'status': 'rejected', 'resetsAt': 1760000000},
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
    final map = <String, Object?>{
      'type': 'result',
      'subtype': 'success',
      'structured_output': {'a': 1},
      'usage': {'input_tokens': 1},
    };
    expect(StreamEvent.fromLine(jsonEncode(map)), StreamEvent.result(map));
  });

  test('a compact_boundary line yields its trigger and pre-compaction '
      'tokens', () {
    final line = jsonEncode({
      'type': 'system',
      'subtype': 'compact_boundary',
      'compact_metadata': {'trigger': 'auto', 'pre_tokens': 150000},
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
}
