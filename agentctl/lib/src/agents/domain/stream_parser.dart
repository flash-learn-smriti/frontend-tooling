import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/entities/stream_event.dart';
import 'package:agentctl/src/agents/domain/pricing.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';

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
        initTools = t;
        initAgents = agents;
        initSkills = skills;
        initSlashCommands = slashCommands;
      case RateLimitEvent(:final String status, :final DateTime? resetsAt):
        if (status == 'rejected' && resetsAt != null) {
          rejectedUntil = resetsAt;
        }
      case CompactBoundaryEvent(:final String? trigger, :final int? preTokens):
        onEvent?.call(
          'context compacted (${trigger ?? '?'}, ${preTokens ?? '?'} tokens)',
        );
      case AssistantEvent(
        :final String messageId,
        :final Usage usage,
        :final List<({Map<String, Object?> input, String name})> toolUses,
        :final String model,
        :final int cacheWrite1h,
      ):
        final String id = messageId.isEmpty ? '${_calls.length}' : messageId;
        _calls[id] = usage;
        _models[id] = model;
        _write1h[id] = cacheWrite1h;
        for (final ({Map<String, Object?> input, String name}) t in toolUses) {
          tools[t.name] = (tools[t.name] ?? 0) + 1;
        }
        final String? summary = _format(toolUses, root);
        if (summary != null) {
          onEvent?.call(summary);
        }
      case OtherEvent():
        break;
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
    final Map<String, ({int calls, int long, double prompt})> perModel =
        <String, ({double prompt, int calls, int long})>{};
    final Map<String, int> streamedOut = <String, int>{};
    for (final MapEntry<String, Usage>(key: String id, value: Usage u)
        in _calls.entries) {
      final String model = _models[id] ?? '';
      final ModelPrice? price = priceOf(model);
      final int w1h = _write1h[id] ?? 0;
      final ModelPrice? rates = price?.forPrompt(u.context);
      final ({int calls, int long, double prompt}) prev =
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
      streamedOut[model] = (streamedOut[model] ?? 0) + u.output;
    }
    final Map<String, Map<String, Object?>> reported =
        <String, Map<String, Object?>>{
          for (final MapEntry<String, Object?> e
              in ((result?['modelUsage'] as Map<String, Object?>?) ??
                      const <String, Object?>{})
                  .entries)
            if (e.value case final Map<String, Object?> m) e.key: m,
        };
    final Map<String, Object?>? r = result;
    if (perModel.isEmpty && reported.isEmpty) {
      return (r?['total_cost_usd'] as num?)?.toDouble() ?? 0;
    }
    final String? main = perModel.entries
        .fold<MapEntry<String, ({double prompt, int calls, int long})>?>(
          null,
          (
            MapEntry<String, ({int calls, int long, double prompt})>? a,
            MapEntry<String, ({int calls, int long, double prompt})> e,
          ) => a == null || e.value.calls > a.value.calls ? e : a,
        )
        ?.key;
    final int? resultOut =
        ((r?['usage'] as Map<String, Object?>?)?['output_tokens'] as num?)
            ?.toInt();
    double total = 0;
    for (final String model in <String>{...perModel.keys, ...reported.keys}) {
      final ModelPrice? price = priceOf(model);
      final Map<String, Object?>? cli = reported[model];
      if (price == null) {
        total += (cli?['costUSD'] as num?)?.toDouble() ?? 0;
        continue;
      }
      final ({int calls, int long, double prompt})? p = perModel[model];
      total += p?.prompt ?? 0;
      final int out = switch (cli) {
        final Map<String, Object?> c? =>
          (c['outputTokens'] as num?)?.toInt() ?? 0,
        null when reported.isEmpty && model == main && resultOut != null =>
          resultOut,
        null => streamedOut[model] ?? 0,
      };
      final double longShare = p == null || p.calls == 0
          ? 0.0
          : p.long / p.calls;
      final ModelPrice long = price.long ?? price;
      total +=
          price.outputCost(out) * (1 - longShare) +
          long.outputCost(out) * longShare;
    }
    return total;
  }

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
