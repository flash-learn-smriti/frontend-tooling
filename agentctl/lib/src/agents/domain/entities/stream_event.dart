import 'dart:convert';

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../chain/domain/ledger.dart';

part 'stream_event.freezed.dart';

/// One line of `claude -p --output-format stream-json`.
@freezed
sealed class StreamEvent with _$StreamEvent {
  const factory StreamEvent.init({
    required List<String> tools,
    required List<String> agents,
    required List<String> skills,
    required List<String> slashCommands,
  }) = InitEvent;
  const factory StreamEvent.assistant({
    required String messageId,
    required Usage usage,
    required List<({String name, Map<String, Object?> input})> toolUses,
    @Default('') String model,

    /// The part of `usage.cacheWrite` written to the 1-hour cache.
    @Default(0) int cacheWrite1h,
  }) = AssistantEvent;
  const factory StreamEvent.rateLimit({
    required String status,
    DateTime? resetsAt,
  }) = RateLimitEvent;
  const factory StreamEvent.compactBoundary({String? trigger, int? preTokens}) =
      CompactBoundaryEvent;
  const factory StreamEvent.result(Map<String, Object?> raw) = ResultEvent;
  const factory StreamEvent.other(String type) = OtherEvent;

  static StreamEvent? fromLine(String line) {
    if (!line.startsWith('{')) return null;
    final Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, Object?>) return null;
    final type = '${decoded['type']}';
    final subtype = decoded['subtype'];
    switch (type) {
      case 'result':
        return StreamEvent.result(decoded);
      case 'system' when subtype == 'init':
        return StreamEvent.init(
          tools: _names(decoded, 'tools'),
          agents: _names(decoded, 'agents'),
          skills: _names(decoded, 'skills'),
          slashCommands: _names(decoded, 'slash_commands'),
        );
      case 'system' when subtype == 'compact_boundary':
        final meta = decoded['compact_metadata'];
        final m = meta is Map<String, Object?>
            ? meta
            : const <String, Object?>{};
        return StreamEvent.compactBoundary(
          trigger: m['trigger'] as String?,
          preTokens: (m['pre_tokens'] as num?)?.toInt(),
        );
      case 'rate_limit_event':
        final info = decoded['rate_limit_info'];
        if (info is! Map<String, Object?>) return StreamEvent.other(type);
        final at = (info['resetsAt'] as num?)?.toInt();
        return StreamEvent.rateLimit(
          status: '${info['status']}',
          resetsAt: at == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(at * 1000),
        );
      case 'assistant':
        final message = decoded['message'];
        if (message is! Map<String, Object?>) return StreamEvent.other(type);
        final usage = message['usage'];
        final content = message['content'];
        final split = usage is Map<String, Object?>
            ? usage['cache_creation']
            : null;
        return StreamEvent.assistant(
          messageId: '${message['id'] ?? ''}',
          model: '${message['model'] ?? ''}',
          cacheWrite1h: split is Map<String, Object?>
              ? (split['ephemeral_1h_input_tokens'] as num?)?.toInt() ?? 0
              : 0,
          usage: Usage.fromResult(usage is Map<String, Object?> ? usage : null),
          toolUses: [
            if (content is List)
              for (final block in content)
                if (block is Map && block['type'] == 'tool_use')
                  (
                    name: '${block['name']}',
                    input: <String, Object?>{
                      if (block['input'] case final Map<dynamic, dynamic> i)
                        for (final e in i.entries) '${e.key}': e.value,
                    },
                  ),
          ],
        );
    }
    return StreamEvent.other(type);
  }

  static List<String> _names(Map<String, Object?> event, String key) => [
    ...?(event[key] as List?)?.map((t) => '$t'),
  ];
}
