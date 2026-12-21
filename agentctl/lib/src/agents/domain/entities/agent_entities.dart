import 'dart:convert';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'agent_entities.freezed.dart';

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
    this.env = const <String, String>{},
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

  final String systemPrompt;
  final bool replaceSystemPrompt;
  final String settingsFile;

  final String settingSources;

  final Map<String, Object?>? schema;

  final List<String>? tools;
  final Map<String, String> env;

  final bool resume;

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

  List<String> args() => <String>[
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
    '--strict-mcp-config',
    '--settings',
    settingsFile,
    if (replaceSystemPrompt) '--system-prompt' else '--append-system-prompt',
    systemPrompt,
    if (resume) ...<String>['--resume', sessionId] else ...<String>[
      '--session-id',
      sessionId,
    ],
    if (schema != null) ...<String>['--json-schema', jsonEncode(schema)],
    if (tools != null) ...<String>['--tools', tools!.join(',')],
  ];
}

@freezed
abstract class AgentOutcome with _$AgentOutcome {
  const factory AgentOutcome({
    required String sessionId,
    @Default(false) bool isError,

    @Default('') String subtype,
    Map<String, Object?>? structured,
    @Default('') String text,
    @Default(Usage()) Usage usage,
    @Default(0) double costUsd,
    @Default(0) int turns,
    @Default(0) int durationMs,
    int? apiErrorStatus,

    DateTime? rateLimitedUntil,
    @Default(<String>[]) List<String> denials,
    @Default(0) int exitCode,

    @Default(0) int calls,
    @Default(0) int firstContext,
    @Default(0) int peakContext,

    @Default(<String, int>{}) Map<String, int> tools,

    String? watchdog,
  }) = _AgentOutcome;
  const AgentOutcome._();

  String? get status => structured?['status'] as String?;

  bool get transient =>
      apiErrorStatus != null &&
      <int>{429, 500, 502, 503, 504, 529}.contains(apiErrorStatus);
}
