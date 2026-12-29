import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/stream_parser.dart';
import 'package:test/test.dart';

int _seq = 0;

String _tool(String name, String input) =>
    '{"type":"assistant","message":{"id":"m${_seq++}","content":'
    '[{"type":"tool_use","name":"$name","input":$input}]}}';

String _toolNoId(String name, String input) =>
    '{"type":"assistant","message":{"content":'
    '[{"type":"tool_use","name":"$name","input":$input}]}}';

void main() {
  test('a line that is not a JSON object is ignored, with no event', () {
    final List<String> events = <String>[];
    final StreamParser p = StreamParser('sid', onEvent: events.add)
      ..add('not json')
      ..add('[1,2,3]')
      ..add('');
    expect(events, isEmpty);
    expect(p.calls, 0);
    expect(p.tools, isEmpty);
    expect(p.result, isNull);
  });

  test('a rejected rate limit without a reset time is not a limit', () {
    final StreamParser p = StreamParser('sid')
      ..add(
        '{"type":"rate_limit_event","rate_limit_info":{"status":"rejected"}}',
      );
    expect(p.rejectedUntil, isNull);
    expect(p.outcome(1).rateLimitedUntil, isNull);
  });

  test('a compaction without metadata reports unknown trigger and size', () {
    final List<String> events = <String>[];
    StreamParser(
      'sid',
      onEvent: events.add,
    ).add('{"type":"system","subtype":"compact_boundary"}');
    expect(events, <String>['context compacted (?, ? tokens)']);
  });

  test('a tool summary names the first of file_path, command, pattern and '
      'path, and a tool with no argument shows its name alone', () {
    final List<String> events = <String>[];
    StreamParser('sid', onEvent: events.add)
      ..add(_tool('Bash', '{"command":"dart test","file_path":"a.dart"}'))
      ..add(_tool('Grep', '{"pattern":"TODO","path":"lib"}'))
      ..add(_tool('Glob', '{"path":"lib"}'))
      ..add(_tool('Agent', '{}'));
    expect(events, <String>['Bash a.dart', 'Grep TODO', 'Glob lib', 'Agent']);
  });

  test('several tool calls in one message are joined with a bar, and the '
      'root prefix is cut from paths', () {
    final List<String> events = <String>[];
    final StreamParser p = StreamParser('sid', onEvent: events.add, root: '/w')
      ..add(
        '{"type":"assistant","message":{"id":"m1","content":['
        '{"type":"tool_use","name":"Read","input":{"file_path":"/w/lib/a.dart"}},'
        '{"type":"tool_use","name":"Edit","input":{"file_path":"/w/lib/b.dart"}}'
        ']}}',
      );
    expect(events, <String>['Read lib/a.dart | Edit lib/b.dart']);
    expect(p.tools, <String, int>{'Read': 1, 'Edit': 1});
  });

  test('a newline in a tool argument is shown as a space, and a summary of '
      'exactly 110 characters is kept whole', () {
    final List<String> events = <String>[];
    StreamParser('sid', onEvent: events.add)
      ..add(_tool('Bash', r'{"command":"a\nb"}'))
      ..add(_tool('Bash', '{"command":"${'x' * 105}"}'))
      ..add(_tool('Bash', '{"command":"${'y' * 106}"}'));
    expect(events, <String>[
      'Bash a b',
      'Bash ${'x' * 105}',
      'Bash ${'y' * 102}…',
    ]);
  });

  test('assistant events without a message id count one call each', () {
    final StreamParser p = StreamParser('sid')
      ..add(_toolNoId('Read', '{}'))
      ..add(_toolNoId('Read', '{}'));
    expect(p.calls, 2);
    expect(p.tools, <String, int>{'Read': 2});
  });

  test('the outcome lists permission denials as tool and JSON input, and '
      'skips entries that are not objects', () {
    final StreamParser p = StreamParser('sid')
      ..add(
        '{"type":"result","subtype":"success","is_error":false,'
        '"permission_denials":[{"tool_name":"Bash","tool_input":{"command":"rm"}},"junk"],'
        '"result":"done"}',
      );
    final AgentOutcome o = p.outcome(0);
    expect(o.denials, <String>['Bash: {"command":"rm"}']);
    expect(o.text, 'done');
    expect(o.structured, isNull);
    expect(o.isError, isFalse);
  });

  test('a structured output that is not an object is dropped', () {
    final StreamParser p = StreamParser('sid')
      ..add('{"type":"result","subtype":"success","structured_output":"yes"}');
    final AgentOutcome o = p.outcome(0);
    expect(o.structured, isNull);
    expect(o.text, '');
    expect(o.sessionId, 'sid');
  });
}
