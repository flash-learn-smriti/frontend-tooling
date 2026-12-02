import 'dart:convert';

import '../../chain/domain/ledger.dart';
import 'entities/agent_entities.dart';
import 'entities/stream_event.dart';
import 'pricing.dart';

/// Parses a `--output-format stream-json` transcript. Pure, for tests.
class StreamParser {
  StreamParser(this.sessionId, {this.onEvent, this.root = ''});

  final String sessionId;
  final void Function(String line)? onEvent;

  /// Stripped from paths in tool summaries.
  final String root;

  Map<String, Object?>? result;
  DateTime? rejectedUntil;

  /// Usage per API call. Every content block of a call arrives as its own
  /// `assistant` event carrying the call's usage, so it is keyed by message id.
  final _calls = <String, Usage>{};
  final _models = <String, String>{};
  final _write1h = <String, int>{};
  final tools = <String, int>{};
  List<String> initTools = const [];
  List<String> initAgents = const [];
  List<String> initSkills = const [];
  List<String> initSlashCommands = const [];

  int get calls => _calls.length;
  Usage get streamed => _calls.values.fold(const Usage(), (a, b) => a + b);
  int get firstContext => _calls.isEmpty ? 0 : _calls.values.first.context;
  int get peakContext =>
      _calls.values.fold(0, (m, u) => u.context > m ? u.context : m);

  /// MCP tools the session loaded despite `--strict-mcp-config`.
  List<String> get leakedTools => [
    for (final t in initTools)
      if (t.startsWith('mcp__')) t,
  ];

  void add(String line) {
    switch (StreamEvent.fromLine(line)) {
      case null:
        return;
      case ResultEvent(:final raw):
        result = raw;
      case InitEvent(
        tools: final t,
        :final agents,
        :final skills,
        :final slashCommands,
      ):
        initTools = t;
        initAgents = agents;
        initSkills = skills;
        initSlashCommands = slashCommands;
      case RateLimitEvent(:final status, :final resetsAt):
        if (status == 'rejected' && resetsAt != null) rejectedUntil = resetsAt;
      case CompactBoundaryEvent(:final trigger, :final preTokens):
        onEvent?.call(
          'context compacted (${trigger ?? '?'}, ${preTokens ?? '?'} tokens)',
        );
      case AssistantEvent(
        :final messageId,
        :final usage,
        :final toolUses,
        :final model,
        :final cacheWrite1h,
      ):
        final id = messageId.isEmpty ? '${_calls.length}' : messageId;
        _calls[id] = usage;
        _models[id] = model;
        _write1h[id] = cacheWrite1h;
        for (final t in toolUses) {
          tools[t.name] = (tools[t.name] ?? 0) + 1;
        }
        final summary = _format(toolUses, root);
        if (summary != null) onEvent?.call(summary);
      case OtherEvent():
        break;
    }
  }

  /// [killedFor] is the subtype of a run the orchestrator stopped:
  /// `budget_exceeded`, `tool_leak` or `timeout` (then [limit] says which).
  AgentOutcome outcome(int exitCode, {String? killedFor, String? limit}) {
    final r = result;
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
        tools: {...tools},
        watchdog: limit,
      );
    }
    final structured = r['structured_output'];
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
      denials: [
        for (final d in (r['permission_denials'] as List?) ?? const [])
          if (d is Map) '${d['tool_name']}: ${jsonEncode(d['tool_input'])}',
      ],
      exitCode: exitCode,
      calls: calls,
      firstContext: firstContext,
      peakContext: peakContext,
      tools: {...tools},
    );
  }

  /// The run's cost at the published list prices (W78): each call's prompt
  /// side at its model's rates (Haiku's by that call's prompt length), and
  /// the output the result counts per model. A model with no listed price is
  /// charged what the CLI reports for it.
  ///
  /// ponytail: a stream's per-call `output_tokens` is the count when the call
  /// began, so a run killed before its result is charged too little output.
  double costUsd() {
    final perModel = <String, ({double prompt, int calls, int long})>{};
    final streamedOut = <String, int>{};
    for (final MapEntry(key: id, value: u) in _calls.entries) {
      final model = _models[id] ?? '';
      final price = priceOf(model);
      final w1h = _write1h[id] ?? 0;
      final rates = price?.forPrompt(u.context);
      final prev = perModel[model] ?? (prompt: 0.0, calls: 0, long: 0);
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
    final reported = <String, Map<String, Object?>>{
      for (final e
          in ((result?['modelUsage'] as Map<String, Object?>?) ?? const {})
              .entries)
        if (e.value case final Map<String, Object?> m) e.key: m,
    };
    final r = result;
    if (perModel.isEmpty && reported.isEmpty) {
      return (r?['total_cost_usd'] as num?)?.toDouble() ?? 0;
    }
    // A result without the per-model split counts output for the main model.
    final main = perModel.entries
        .fold<MapEntry<String, ({double prompt, int calls, int long})>?>(
          null,
          (a, e) => a == null || e.value.calls > a.value.calls ? e : a,
        )
        ?.key;
    final resultOut =
        ((r?['usage'] as Map<String, Object?>?)?['output_tokens'] as num?)
            ?.toInt();
    var total = 0.0;
    for (final model in {...perModel.keys, ...reported.keys}) {
      final price = priceOf(model);
      final cli = reported[model];
      if (price == null) {
        total += (cli?['costUSD'] as num?)?.toDouble() ?? 0;
        continue;
      }
      final p = perModel[model];
      total += p?.prompt ?? 0;
      final out = switch (cli) {
        final c? => (c['outputTokens'] as num?)?.toInt() ?? 0,
        null when reported.isEmpty && model == main && resultOut != null =>
          resultOut,
        null => streamedOut[model] ?? 0,
      };
      final longShare = p == null || p.calls == 0 ? 0.0 : p.long / p.calls;
      final long = price.long ?? price;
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
    final parts = <String>[];
    for (final t in uses) {
      final arg =
          t.input['file_path'] ??
          t.input['command'] ??
          t.input['pattern'] ??
          t.input['path'] ??
          '';
      var text = '${t.name} $arg'.replaceAll('\n', ' ').trim();
      if (root.isNotEmpty) text = text.replaceAll('$root/', '');
      if (text.length > 110) text = '${text.substring(0, 107)}…';
      parts.add(text);
    }
    return parts.isEmpty ? null : parts.join(' | ');
  }
}
