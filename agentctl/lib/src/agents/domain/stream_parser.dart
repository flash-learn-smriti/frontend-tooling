import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/entities/stream_event.dart';
import 'package:agentctl/src/agents/domain/pricing.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';

typedef _ModelTotals = ({int calls, int long, double prompt});

class StreamParser {
  StreamParser(this.sessionId, {this.onEvent, this.root = ''});

  final String sessionId;
  final void Function(String line)? onEvent;

  final String root;

  Map<String, Object?>? result;
  DateTime? rejectedUntil;

  /// ponytail: Keys usage by message id because each content block of one API
  /// call arrives as its own assistant event carrying the same usage.
  final Map<String, Usage> _calls = <String, Usage>{};
  final Map<String, String> _models = <String, String>{};
  final Map<String, int> _write1h = <String, int>{};
  final Map<String, int> tools = <String, int>{};
  List<String> initTools = const <String>[];
  List<String> initAgents = const <String>[];
  List<String> initSkills = const <String>[];
  List<String> initSlashCommands = const <String>[];

  int get calls => _calls.length;
  Usage get streamed =>
      _calls.values.fold(const Usage(), (Usage a, Usage b) => a + b);
  int get firstContext => _calls.isEmpty ? 0 : _calls.values.first.context;
  int get peakContext =>
      _calls.values.fold(0, (int m, Usage u) => u.context > m ? u.context : m);

  List<String> get leakedTools => <String>[
    for (final String t in initTools)
      if (t.startsWith('mcp__')) t,
  ];

  void add(String line) {
    switch (StreamEvent.fromLine(line)) {
      case null:
        return;
      case ResultEvent(:final Map<String, Object?> raw):
        result = raw;
      case InitEvent(
        tools: final List<String> t,
        :final List<String> agents,
        :final List<String> skills,
        :final List<String> slashCommands,
      ):
        _recordInit(t, agents, skills, slashCommands);
      case RateLimitEvent(:final String status, :final DateTime? resetsAt):
        _recordRateLimit(status, resetsAt);
      case CompactBoundaryEvent(:final String? trigger, :final int? preTokens):
        onEvent?.call(_compactNotice(trigger, preTokens));
      case final AssistantEvent event:
        _recordAssistant(event);
      case OtherEvent():
        break;
    }
  }

  void _recordInit(
    List<String> t,
    List<String> agents,
    List<String> skills,
    List<String> slashCommands,
  ) {
    initTools = t;
    initAgents = agents;
    initSkills = skills;
    initSlashCommands = slashCommands;
  }

  void _recordRateLimit(String status, DateTime? resetsAt) {
    if (status == 'rejected' && resetsAt != null) {
      rejectedUntil = resetsAt;
    }
  }

  String _compactNotice(String? trigger, int? preTokens) =>
      'context compacted (${trigger ?? '?'}, ${preTokens ?? '?'} tokens)';

  void _recordAssistant(AssistantEvent event) {
    final String id = event.messageId.isEmpty
        ? '${_calls.length}'
        : event.messageId;
    _calls[id] = event.usage;
    _models[id] = event.model;
    _write1h[id] = event.cacheWrite1h;
    for (final ({Map<String, Object?> input, String name}) t
        in event.toolUses) {
      tools[t.name] = (tools[t.name] ?? 0) + 1;
    }
    final String? summary = _format(event.toolUses, root);
    if (summary != null) {
      onEvent?.call(summary);
    }
  }

  AgentOutcome outcome(int exitCode, {String? killedFor, String? limit}) {
    final Map<String, Object?>? r = result;
    if (r == null || killedFor != null) {
      return AgentOutcome(
        sessionId: sessionId,
        isError: true,
        subtype: killedFor ?? 'crash',
        usage: streamed,
        costUsd: costUsd(),
        turns: calls,
        rateLimitedUntil: rejectedUntil,
        exitCode: exitCode,
        calls: calls,
        firstContext: firstContext,
        peakContext: peakContext,
        tools: <String, int>{...tools},
        watchdog: limit,
      );
    }
    final Object? structured = r['structured_output'];
    return AgentOutcome(
      sessionId: '${r['session_id'] ?? sessionId}',
      isError: r['is_error'] == true,
      subtype: '${r['subtype'] ?? ''}',
      structured: structured is Map<String, Object?> ? structured : null,
      text: '${r['result'] ?? ''}',
      usage: Usage.fromResult(r['usage'] as Map<String, Object?>?),
      costUsd: costUsd(),
      turns: (r['num_turns'] as num?)?.toInt() ?? 0,
      durationMs: (r['duration_ms'] as num?)?.toInt() ?? 0,
      apiErrorStatus: (r['api_error_status'] as num?)?.toInt(),
      rateLimitedUntil: rejectedUntil,
      denials: <String>[
        for (final Object? d
            in (r['permission_denials'] as List<Object?>?) ?? const <Object?>[])
          if (d is Map) '${d['tool_name']}: ${jsonEncode(d['tool_input'])}',
      ],
      exitCode: exitCode,
      calls: calls,
      firstContext: firstContext,
      peakContext: peakContext,
      tools: <String, int>{...tools},
    );
  }

  /// ponytail: a stream's per-call `output_tokens` is the count when the call
  /// began, so a run killed before its result is charged too little output.
  double costUsd() {
    final Map<String, Object?>? r = result;
    final Map<String, _ModelTotals> perModel = _promptTotals();
    final Map<String, Map<String, Object?>> reported = _reportedUsage();
    if (perModel.isEmpty && reported.isEmpty) {
      return (r?['total_cost_usd'] as num?)?.toDouble() ?? 0;
    }
    final _CostTally tally = _CostTally(
      perModel: perModel,
      streamedOut: _streamedOutput(),
      reported: reported,
      main: _mainModel(perModel),
      resultOut:
          ((r?['usage'] as Map<String, Object?>?)?['output_tokens'] as num?)
              ?.toInt(),
    );
    double total = 0;
    for (final String model in <String>{...perModel.keys, ...reported.keys}) {
      final ModelPrice? price = priceOf(model);
      final Map<String, Object?>? cli = reported[model];
      if (price == null) {
        total += (cli?['costUSD'] as num?)?.toDouble() ?? 0;
        continue;
      }
      total += perModel[model]?.prompt ?? 0;
      total += tally.outputCost(model, price, cli);
    }
    return total;
  }

  Map<String, _ModelTotals> _promptTotals() {
    final Map<String, _ModelTotals> perModel = <String, _ModelTotals>{};
    for (final MapEntry<String, Usage>(key: String id, value: Usage u)
        in _calls.entries) {
      final String model = _models[id] ?? '';
      final ModelPrice? price = priceOf(model);
      final int w1h = _write1h[id] ?? 0;
      final ModelPrice? rates = price?.forPrompt(u.context);
      final _ModelTotals prev =
          perModel[model] ?? (prompt: 0.0, calls: 0, long: 0);
      perModel[model] = (
        prompt:
            prev.prompt +
            (rates?.promptCost(
                  input: u.input,
                  cacheRead: u.cacheRead,
                  cacheWrite5m: u.cacheWrite - w1h,
                  cacheWrite1h: w1h,
                ) ??
                0),
        calls: prev.calls + 1,
        long: prev.long + (rates != null && !identical(rates, price) ? 1 : 0),
      );
    }
    return perModel;
  }

  Map<String, int> _streamedOutput() {
    final Map<String, int> streamedOut = <String, int>{};
    for (final MapEntry<String, Usage>(key: String id, value: Usage u)
        in _calls.entries) {
      final String model = _models[id] ?? '';
      streamedOut[model] = (streamedOut[model] ?? 0) + u.output;
    }
    return streamedOut;
  }

  Map<String, Map<String, Object?>> _reportedUsage() =>
      <String, Map<String, Object?>>{
        for (final MapEntry<String, Object?> e
            in ((result?['modelUsage'] as Map<String, Object?>?) ??
                    const <String, Object?>{})
                .entries)
          if (e.value case final Map<String, Object?> m) e.key: m,
      };

  static String? _mainModel(Map<String, _ModelTotals> perModel) => perModel
      .entries
      .fold<MapEntry<String, _ModelTotals>?>(
        null,
        (MapEntry<String, _ModelTotals>? a, MapEntry<String, _ModelTotals> e) =>
            a == null || e.value.calls > a.value.calls ? e : a,
      )
      ?.key;

  static String? _format(
    List<({String name, Map<String, Object?> input})> uses,
    String root,
  ) {
    final List<String> parts = <String>[];
    for (final ({Map<String, Object?> input, String name}) t in uses) {
      final Object arg =
          t.input['file_path'] ??
          t.input['command'] ??
          t.input['pattern'] ??
          t.input['path'] ??
          '';
      String text = '${t.name} $arg'.replaceAll('\n', ' ').trim();
      if (root.isNotEmpty) {
        text = text.replaceAll('$root/', '');
      }
      if (text.length > 110) {
        text = '${text.substring(0, 107)}…';
      }
      parts.add(text);
    }
    return parts.isEmpty ? null : parts.join(' | ');
  }
}

class _CostTally {
  _CostTally({
    required this.perModel,
    required this.streamedOut,
    required this.reported,
    required this.main,
    required this.resultOut,
  });

  final Map<String, _ModelTotals> perModel;
  final Map<String, int> streamedOut;
  final Map<String, Map<String, Object?>> reported;
  final String? main;
  final int? resultOut;

  double outputCost(String model, ModelPrice price, Map<String, Object?>? cli) {
    final _ModelTotals? p = perModel[model];
    final double longShare = p == null || p.calls == 0 ? 0.0 : p.long / p.calls;
    final int out = _outputTokens(model, cli);
    final ModelPrice long = price.long ?? price;
    return price.outputCost(out) * (1 - longShare) +
        long.outputCost(out) * longShare;
  }

  int _outputTokens(String model, Map<String, Object?>? cli) {
    if (cli != null) {
      return (cli['outputTokens'] as num?)?.toInt() ?? 0;
    }
    if (reported.isEmpty && model == main) {
      final int? fromResult = resultOut;
      if (fromResult != null) {
        return fromResult;
      }
    }
    return streamedOut[model] ?? 0;
  }
}
