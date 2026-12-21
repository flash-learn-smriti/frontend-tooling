import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/pricing.dart';
import 'package:agentctl/src/agents/domain/stream_parser.dart';
import 'package:test/test.dart';

String _call(
  String id,
  String model, {
  int input = 0,
  int output = 0,
  int read = 0,
  int write5m = 0,
  int write1h = 0,
}) =>
    '{"type":"assistant","message":{"id":"$id","model":"$model","content":[],'
    '"usage":{"input_tokens":$input,"output_tokens":$output,'
    '"cache_read_input_tokens":$read,'
    '"cache_creation_input_tokens":${write5m + write1h},'
    '"cache_creation":{"ephemeral_5m_input_tokens":$write5m,'
    '"ephemeral_1h_input_tokens":$write1h}}}}';

String _result(Map<String, Object> modelUsage, {double cli = 0}) =>
    '{"type":"result","subtype":"success","total_cost_usd":$cli,'
    '"usage":{"output_tokens":0},"modelUsage":{${<String>[for (final MapEntry<String, Object> e in modelUsage.entries) '"${e.key}":${e.value}'].join(',')}}}';

void main() {
  test('a Sonnet 5.5 run costs the listed prices: input, 1-hour cache writes, '
      'cache reads, output (W78)', () {
    final StreamParser p = StreamParser('s')
      ..add(
        _call(
          'm1',
          'claude-sonnet-5-5',
          input: 18,
          output: 3,
          read: 243847,
          write1h: 39054,
        ),
      )
      ..add(
        _result(<String, Object>{'claude-sonnet-5-5': '{"outputTokens":4646}'}),
      );
    expect(p.outcome(0).costUsd, closeTo(0.2270967, 1e-9));
  });

  test('a 5-minute cache write costs 1.25x input, a 1-hour one 2x (W78)', () {
    final StreamParser p = StreamParser('s')
      ..add(_call('m1', 'claude-opus-5-5', write5m: 1000000))
      ..add(_call('m2', 'claude-opus-5-5', write1h: 1000000));
    expect(p.costUsd(), closeTo(5 + 8, 1e-9));
  });

  test('a Haiku 5.5 prompt over 100,000 tokens pays long-prompt prices; '
      'a shorter one base prices (W78)', () {
    final StreamParser p = StreamParser('s')
      ..add(_call('m1', 'claude-haiku-5-5', read: 200000))
      ..add(_call('m2', 'claude-haiku-5-5', input: 1000, read: 9000))
      ..add(
        _result(<String, Object>{'claude-haiku-5-5': '{"outputTokens":2000}'}),
      );
    expect(
      p.costUsd(),
      closeTo((200000 * 0.05 + 1000 * 0.1 + 9000 * 0.01 + 3000) / 1e6, 1e-12),
    );
  });

  test(
    'a run killed before its result is charged its streamed calls (W78)',
    () {
      final StreamParser p = StreamParser('s')
        ..add(_call('m1', 'claude-sonnet-5-5', input: 1000, output: 100));
      final AgentOutcome o = p.outcome(-15, killedFor: 'budget_exceeded');
      expect(o.costUsd, closeTo((1000 * 2 + 100 * 10) / 1e6, 1e-12));
    },
  );

  test('an unlisted model costs what the CLI reports; with no call seen, '
      'the run costs the CLI total (W78)', () {
    final StreamParser p = StreamParser('s')
      ..add(_call('m1', 'claude-new-9', input: 1000))
      ..add(
        _result(<String, Object>{
          'claude-new-9': '{"outputTokens":5,"costUSD":0.25}',
        }),
      );
    expect(p.costUsd(), 0.25);

    final StreamParser empty = StreamParser('s')
      ..add(_result(<String, Object>{}, cli: 0.5));
    expect(empty.costUsd(), 0.5);
  });

  test('a result without per-model usage charges its output to the model '
      'that made the most calls (W78)', () {
    final StreamParser p = StreamParser('s')
      ..add(_call('m1', 'claude-opus-5-5', output: 1))
      ..add(
        '{"type":"result","subtype":"success","usage":{"output_tokens":1000}}',
      );
    expect(p.costUsd(), closeTo(1000 * 20 / 1e6, 1e-12));
  });

  test('priceOf matches a model id with a suffix and knows no other '
      'model (W78)', () {
    expect(
      priceOf('claude-sonnet-5-5[1m]'),
      same(modelPrices['claude-sonnet-5-5']),
    );
    expect(priceOf('claude-sonnet-4-6'), isNull);
  });
}
