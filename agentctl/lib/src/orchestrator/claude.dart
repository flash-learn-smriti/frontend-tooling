import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'ledger.dart';
import 'supervisor.dart';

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
    this.calls = 0,
    this.firstContext = 0,
    this.peakContext = 0,
    this.tools = const {},
    this.watchdog,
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

  /// API calls the run made, and the context the first and largest sent.
  final int calls;
  final int firstContext;
  final int peakContext;

  /// Tool name → calls.
  final Map<String, int> tools;

  /// Which watchdog limit stopped a `timeout` run: `idle` or `max`.
  final String? watchdog;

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
      case 'system' when decoded['subtype'] == 'init':
        initTools = _names(decoded, 'tools');
        initAgents = _names(decoded, 'agents');
        initSkills = _names(decoded, 'skills');
        initSlashCommands = _names(decoded, 'slash_commands');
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
        _count(decoded);
        final summary = toolSummary(decoded, root: root);
        if (summary != null) onEvent?.call(summary);
    }
  }

  static List<String> _names(Map<String, Object?> event, String key) => [
    ...?(event[key] as List?)?.map((t) => '$t'),
  ];

  void _count(Map<String, Object?> event) {
    final message = event['message'];
    if (message is! Map<String, Object?>) return;
    final usage = message['usage'];
    if (usage is Map<String, Object?>) {
      _calls['${message['id'] ?? _calls.length}'] = Usage.fromResult(usage);
    }
    final content = message['content'];
    if (content is! List) return;
    for (final block in content) {
      if (block is Map && block['type'] == 'tool_use') {
        final name = '${block['name']}';
        tools[name] = (tools[name] ?? 0) + 1;
      }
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
///
/// The agent runs in its own process group (`setsid`), so a kill reaches the
/// Bash commands it started too. A watchdog kills it when its stream is silent
/// for [idleLimit] or the launch outlasts [maxLimit].
class ClaudeCli implements AgentRunner {
  ClaudeCli({
    required this.worktree,
    required this.baseEnv,
    required this.transcriptPath,
    this.log,
    this.executable = 'claude',
    this.idleLimit,
    this.maxLimit,
    this.supervisor,
    this.onActivity,
    this.watchEvery = const Duration(seconds: 5),
  });

  final String worktree;
  final Map<String, String> baseEnv;
  final String Function(String session) transcriptPath;
  final void Function(String line)? log;

  /// The program to launch; tests point it at a script.
  final String executable;
  final Duration? idleLimit;
  final Duration? maxLimit;
  final Supervisor? supervisor;

  /// Called for every line the agent writes: a sign of life.
  final void Function()? onActivity;

  /// How often the watchdog looks at the clock.
  final Duration watchEvery;

  /// Auto-compaction stays on: a long run summarizes its context instead of
  /// overflowing it.
  static Map<String, String> agentEnv(
    Map<String, String> base,
    Map<String, String> spec,
  ) =>
      {
          ...base,
          ...spec,
          // The Flutter tool reports to google-analytics.com; agents are offline.
          'FLUTTER_SUPPRESS_ANALYTICS': 'true',
          'DO_NOT_TRACK': '1',
        }
        ..remove('XDG_RUNTIME_DIR')
        ..remove('DISABLE_AUTO_COMPACT')
        ..remove('DISABLE_COMPACT');

  @override
  Future<AgentOutcome> run(AgentSpec spec) async {
    supervisor?.guard();
    final env = agentEnv(baseEnv, spec.env);
    final process = await Process.start(
      'setsid',
      ['--wait', executable, ...spec.args()],
      workingDirectory: worktree,
      environment: env,
      includeParentEnvironment: false,
    );
    supervisor?.register(process.pid);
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
    String? killedFor;
    String? limitHit;
    final started = DateTime.now();
    var lastLine = started;
    void kill(String reason) {
      killedFor = reason;
      log?.call(
        '      · killed: $reason${limitHit == null ? '' : ' ($limitHit)'}',
      );
      unawaited(killGroup(process.pid));
    }

    final watchdog = Timer.periodic(watchEvery, (_) {
      if (killedFor != null) return;
      final t = DateTime.now();
      final idle = idleLimit, max = maxLimit;
      if (idle != null && t.difference(lastLine) > idle) {
        limitHit = 'idle';
      } else if (max != null && t.difference(started) > max) {
        limitHit = 'max';
      } else {
        return;
      }
      kill('timeout');
    });
    final limit = spec.tokenLimit;
    try {
      await process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .forEach((line) {
            lastLine = DateTime.now();
            onActivity?.call();
            sink.writeln(line);
            parser.add(line);
            if (killedFor != null) return;
            if (parser.leakedTools.isNotEmpty) {
              kill('tool_leak');
            } else if (limit != null && parser.streamed.total > limit) {
              kill('budget_exceeded');
            }
          });
      await errDone;
      final code = await process.exitCode;
      if (stderr.isNotEmpty) sink.writeln('# stderr: $stderr');
      await sink.close();
      return parser.outcome(code, killedFor: killedFor, limit: limitHit);
    } finally {
      watchdog.cancel();
      supervisor?.unregister(process.pid);
    }
  }
}
