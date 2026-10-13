import 'dart:convert';

import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../orchestrator/ledger.dart';

part 'agent_entities.freezed.dart';

/// One headless `claude -p` launch.
class AgentSpec {
  const AgentSpec({
    required this.role,
    required this.model,
    required this.effort,
    required this.maxTurns,
    required this.sessionId,
    required this.prompt,
    required this.systemPrompt,
    required this.settingsFile,
    this.schema,
    this.tools,
    this.env = const {},
    this.resume = false,
    this.tokenLimit,
    this.replaceSystemPrompt = false,
    this.settingSources = 'project',
  });

  final String role;
  final String model;
  final String effort;
  final int maxTurns;
  final String sessionId;
  final String prompt;

  /// The role's instructions: appended to Claude Code's own system prompt,
  /// or replacing it when [replaceSystemPrompt].
  final String systemPrompt;
  final bool replaceSystemPrompt;
  final String settingsFile;

  /// `--setting-sources`: the settings layers Claude Code reads besides
  /// [settingsFile]. Empty reads none; `probe-context` measures what that saves.
  final String settingSources;

  /// JSON schema of the structured result, if the role returns one.
  final Map<String, Object?>? schema;

  /// Built-in tools the role may use; null keeps the default set, `[]` none.
  final List<String>? tools;
  final Map<String, String> env;

  /// Continue [sessionId] instead of starting it.
  final bool resume;

  /// The run is killed once its streamed usage passes this many tokens.
  final int? tokenLimit;

  AgentSpec copyWith({
    String? sessionId,
    String? prompt,
    bool? resume,
    int? tokenLimit,
  }) => AgentSpec(
    role: role,
    model: model,
    effort: effort,
    maxTurns: maxTurns,
    sessionId: sessionId ?? this.sessionId,
    prompt: prompt ?? this.prompt,
    systemPrompt: systemPrompt,
    settingsFile: settingsFile,
    schema: schema,
    tools: tools,
    env: env,
    resume: resume ?? false,
    tokenLimit: tokenLimit ?? this.tokenLimit,
    replaceSystemPrompt: replaceSystemPrompt,
    settingSources: settingSources,
  );

  AgentSpec resumed(String prompt) => copyWith(prompt: prompt, resume: true);

  List<String> args() => [
    '-p',
    prompt,
    '--output-format',
    'stream-json',
    '--verbose',
    '--model',
    model,
    '--effort',
    effort,
    '--max-turns',
    '$maxTurns',
    '--permission-mode',
    'dontAsk',
    '--setting-sources',
    settingSources,
    // No MCP server, the claude.ai connectors included (W19): their schemas
    // were half of every turn's context.
    '--strict-mcp-config',
    '--settings',
    settingsFile,
    replaceSystemPrompt ? '--system-prompt' : '--append-system-prompt',
    systemPrompt,
    if (resume) ...['--resume', sessionId] else ...['--session-id', sessionId],
    if (schema != null) ...['--json-schema', jsonEncode(schema)],
    if (tools != null) ...['--tools', tools!.join(',')],
  ];
}

/// How one launch ended.
@freezed
abstract class AgentOutcome with _$AgentOutcome {
  const AgentOutcome._();

  const factory AgentOutcome({
    required String sessionId,
    @Default(false) bool isError,

    /// `success`, `error_max_turns`, `error_during_execution`, … or `crash`
    /// when the process died without a result.
    @Default('') String subtype,
    Map<String, Object?>? structured,
    @Default('') String text,
    @Default(Usage()) Usage usage,
    @Default(0) double costUsd,
    @Default(0) int turns,
    @Default(0) int durationMs,
    int? apiErrorStatus,

    /// Set when the plan's usage limit rejected a request, from the stream's
    /// `rate_limit_event`.
    DateTime? rateLimitedUntil,
    @Default([]) List<String> denials,
    @Default(0) int exitCode,

    /// API calls the run made, and the context the first and largest sent.
    @Default(0) int calls,
    @Default(0) int firstContext,
    @Default(0) int peakContext,

    /// Tool name → calls.
    @Default({}) Map<String, int> tools,

    /// Which watchdog limit stopped a `timeout` run: `idle` or `max`.
    String? watchdog,
  }) = _AgentOutcome;

  String? get status => structured?['status'] as String?;

  bool get transient =>
      apiErrorStatus != null &&
      {429, 500, 502, 503, 504, 529}.contains(apiErrorStatus);
}
