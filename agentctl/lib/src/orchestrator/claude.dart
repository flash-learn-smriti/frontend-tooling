import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'ledger.dart';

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
  });

  final String role;
  final String model;
  final String effort;
  final int maxTurns;
  final String sessionId;
  final String prompt;

  /// Appended to Claude Code's own system prompt: the role's instructions.
  final String systemPrompt;
  final String settingsFile;

  /// JSON schema of the structured result, if the role returns one.
  final Map<String, Object?>? schema;

  /// Built-in tools the role may use; null keeps the default set, `[]` none.
  final List<String>? tools;
  final Map<String, String> env;

  /// Continue [sessionId] instead of starting it.
  final bool resume;

  AgentSpec resumed(String prompt) => AgentSpec(
    role: role,
    model: model,
    effort: effort,
    maxTurns: maxTurns,
    sessionId: sessionId,
    prompt: prompt,
    systemPrompt: systemPrompt,
    settingsFile: settingsFile,
    schema: schema,
    tools: tools,
    env: env,
    resume: true,
  );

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
    'project',
    '--settings',
    settingsFile,
    '--append-system-prompt',
    systemPrompt,
    if (resume) ...['--resume', sessionId] else ...['--session-id', sessionId],
    if (schema != null) ...['--json-schema', jsonEncode(schema)],
    if (tools != null) ...['--tools', tools!.join(',')],
  ];
}

/// How one launch ended.
class AgentOutcome {
  AgentOutcome({
    required this.sessionId,
    this.isError = false,
    this.subtype = '',
    this.structured,
    this.text = '',
    this.usage = const Usage(),
    this.costUsd = 0,
    this.turns = 0,
    this.durationMs = 0,
    this.apiErrorStatus,
    this.rateLimitedUntil,
    this.denials = const [],
    this.exitCode = 0,
  });

  final String sessionId;
  final bool isError;

  /// `success`, `error_max_turns`, `error_during_execution`, … or `crash`
  /// when the process died without a result.
  final String subtype;
  final Map<String, Object?>? structured;
  final String text;
  final Usage usage;
  final double costUsd;
  final int turns;
  final int durationMs;
  final int? apiErrorStatus;

  /// Set when the plan's usage limit rejected a request, from the stream's
  /// `rate_limit_event`.
  final DateTime? rateLimitedUntil;
  final List<String> denials;
  final int exitCode;

  String? get status => structured?['status'] as String?;

  bool get transient =>
      apiErrorStatus != null &&
      {429, 500, 502, 503, 504, 529}.contains(apiErrorStatus);
}

abstract interface class AgentRunner {
  Future<AgentOutcome> run(AgentSpec spec);
}

/// Parses a `--output-format stream-json` transcript. Pure, for tests.
class StreamParser {
  StreamParser(this.sessionId, {this.onEvent, this.root = ''});

  final String sessionId;
  final void Function(String line)? onEvent;

  /// Stripped from paths in tool summaries.
  final String root;

  Map<String, Object?>? result;
  DateTime? rejectedUntil;

  void add(String line) {
    if (!line.startsWith('{')) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on FormatException {
      return;
    }
    if (decoded is! Map<String, Object?>) return;
    switch (decoded['type']) {
      case 'result':
        result = decoded;
      case 'rate_limit_event':
        final info = decoded['rate_limit_info'];
        if (info is Map<String, Object?> && info['status'] == 'rejected') {
          final at = (info['resetsAt'] as num?)?.toInt();
          if (at != null) {
            rejectedUntil = DateTime.fromMillisecondsSinceEpoch(at * 1000);
          }
        }
      case 'system' when decoded['subtype'] == 'compact_boundary':
        final meta = decoded['compact_metadata'];
        final m = meta is Map<String, Object?>
            ? meta
            : const <String, Object?>{};
        onEvent?.call(
          'context compacted (${m['trigger'] ?? '?'}, ${m['pre_tokens'] ?? '?'} tokens)',
        );
      case 'assistant':
        final summary = toolSummary(decoded, root: root);
        if (summary != null) onEvent?.call(summary);
    }
  }

  AgentOutcome outcome(int exitCode) {
    final r = result;
    if (r == null) {
      return AgentOutcome(
        sessionId: sessionId,
        isError: true,
        subtype: 'crash',
        rateLimitedUntil: rejectedUntil,
        exitCode: exitCode,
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
    );
  }

  /// `Edit packages/x.dart`, `Bash flutter test …` for an assistant message
  /// that calls tools; null otherwise.
  static String? toolSummary(Map<String, Object?> message, {String root = ''}) {
    final content = (message['message'] as Map?)?['content'];
    if (content is! List) return null;
    final parts = <String>[];
    for (final block in content) {
      if (block is! Map || block['type'] != 'tool_use') continue;
      final input = block['input'];
      final arg = input is Map
          ? (input['file_path'] ??
                input['command'] ??
                input['pattern'] ??
                input['path'] ??
                '')
          : '';
      var text = '${block['name']} $arg'.replaceAll('\n', ' ').trim();
      if (root.isNotEmpty) text = text.replaceAll('$root/', '');
      if (text.length > 110) text = '${text.substring(0, 107)}…';
      parts.add(text);
    }
    return parts.isEmpty ? null : parts.join(' | ');
  }
}

/// Runs `claude -p` in the worktree, streaming a one-line summary of each tool
/// call to [log] and the raw transcript to [transcriptPath].
class ClaudeCli implements AgentRunner {
  ClaudeCli({
    required this.worktree,
    required this.baseEnv,
    required this.transcriptPath,
    this.log,
  });

  final String worktree;
  final Map<String, String> baseEnv;
  final String Function(String session) transcriptPath;
  final void Function(String line)? log;

  /// Auto-compaction stays on: a long run summarizes its context instead of
  /// overflowing it.
  static Map<String, String> agentEnv(
    Map<String, String> base,
    Map<String, String> spec,
  ) => {...base, ...spec}
    ..remove('XDG_RUNTIME_DIR')
    ..remove('DISABLE_AUTO_COMPACT')
    ..remove('DISABLE_COMPACT');

  @override
  Future<AgentOutcome> run(AgentSpec spec) async {
    final env = agentEnv(baseEnv, spec.env);
    final process = await Process.start(
      'claude',
      spec.args(),
      workingDirectory: worktree,
      environment: env,
      includeParentEnvironment: false,
    );
    unawaited(process.stdin.close());
    final transcript = File(transcriptPath(spec.sessionId))
      ..parent.createSync(recursive: true);
    final sink = transcript.openWrite(mode: FileMode.append);
    final parser = StreamParser(
      spec.sessionId,
      root: worktree,
      onEvent: (s) => log?.call('      · $s'),
    );
    final stderr = StringBuffer();
    final errDone = process.stderr
        .transform(utf8.decoder)
        .forEach(stderr.write);
    await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .forEach((line) {
          sink.writeln(line);
          parser.add(line);
        });
    await errDone;
    final code = await process.exitCode;
    if (stderr.isNotEmpty) sink.writeln('# stderr: $stderr');
    await sink.close();
    return parser.outcome(code);
  }
}
