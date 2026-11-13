import 'dart:convert';

import '../../chain/domain/ledger.dart';
import 'entities/agent_entities.dart';
import 'entities/stream_event.dart';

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
      case AssistantEvent(:final messageId, :final usage, :final toolUses):
        _calls[messageId.isEmpty ? '${_calls.length}' : messageId] = usage;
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
      costUsd: (r['total_cost_usd'] as num?)?.toDouble() ?? 0,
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
