import 'dart:convert';
import 'dart:io';

import 'state_file.dart';

/// Token usage of one `claude -p` run.
class Usage {
  const Usage({
    this.input = 0,
    this.output = 0,
    this.cacheRead = 0,
    this.cacheWrite = 0,
  });

  factory Usage.fromResult(Map<String, Object?>? usage) {
    int n(String k) => (usage?[k] as num?)?.toInt() ?? 0;
    return Usage(
      input: n('input_tokens'),
      output: n('output_tokens'),
      cacheRead: n('cache_read_input_tokens'),
      cacheWrite: n('cache_creation_input_tokens'),
    );
  }

  factory Usage.fromJson(Map<String, Object?> j) => Usage(
    input: (j['input'] as num?)?.toInt() ?? 0,
    output: (j['output'] as num?)?.toInt() ?? 0,
    cacheRead: (j['cache_read'] as num?)?.toInt() ?? 0,
    cacheWrite: (j['cache_write'] as num?)?.toInt() ?? 0,
  );

  final int input;
  final int output;
  final int cacheRead;
  final int cacheWrite;

  /// Every token the run processed, cache reads included.
  int get total => input + output + cacheRead + cacheWrite;

  /// The context one API call sent: everything but its output.
  int get context => input + cacheRead + cacheWrite;

  Usage operator +(Usage o) => Usage(
    input: input + o.input,
    output: output + o.output,
    cacheRead: cacheRead + o.cacheRead,
    cacheWrite: cacheWrite + o.cacheWrite,
  );

  Map<String, Object?> toJson() => {
    'input': input,
    'output': output,
    'cache_read': cacheRead,
    'cache_write': cacheWrite,
    'total': total,
  };
}

/// Append-only JSONL log of every agent run and gate of one chain on this
/// machine. Git trailers, not the ledger, decide what is done.
class Ledger {
  Ledger(this.path);

  final String path;

  /// Lines the last [read] could not decode: a kill mid-append leaves a
  /// half line, and a ledger is worth reading around it.
  int skippedLines = 0;

  void append(Map<String, Object?> record) => appendLine(
    path,
    jsonEncode({'ts': DateTime.now().toUtc().toIso8601String(), ...record}),
  );

  List<Map<String, Object?>> read() {
    skippedLines = 0;
    final file = File(path);
    if (!file.existsSync()) return const [];
    final records = <Map<String, Object?>>[];
    for (final line in file.readAsLinesSync()) {
      if (line.trim().isEmpty) continue;
      try {
        records.add(jsonDecode(line) as Map<String, Object?>);
      } on FormatException {
        skippedLines++;
      } on TypeError {
        skippedLines++;
      }
    }
    return records;
  }

  Iterable<Map<String, Object?>> get agentRuns =>
      read().where((r) => r['kind'] == 'agent');

  Usage get usage => agentRuns.fold(
    const Usage(),
    (sum, r) => sum + Usage.fromJson(r['usage']! as Map<String, Object?>),
  );

  double get costUsd => agentRuns.fold(
    0,
    (sum, r) => sum + ((r['cost_usd'] as num?)?.toDouble() ?? 0),
  );

  int get sleptSeconds => read()
      .where((r) => r['kind'] == 'sleep')
      .fold(0, (sum, r) => sum + ((r['seconds'] as num?)?.toInt() ?? 0));
}

/// What was running when the orchestrator last stopped, so a re-run resumes
/// the same agent session instead of starting over.
class InProgress {
  InProgress({
    required this.chain,
    required this.key,
    required this.role,
    required this.rung,
    required this.attempt,
    required this.session,
    required this.model,
    required this.effort,
    this.savedAt,
  });

  factory InProgress.fromJson(Map<String, Object?> j) => InProgress(
    chain: '${j['chain']}',
    key: '${j['key']}',
    role: '${j['role']}',
    rung: (j['rung']! as num).toInt(),
    attempt: (j['attempt']! as num).toInt(),
    session: '${j['session']}',
    model: '${j['model']}',
    effort: '${j['effort']}',
    savedAt: DateTime.tryParse('${j['savedAt']}'),
  );

  /// Null when [path] is missing or damaged (a damaged one is set aside).
  static InProgress? load(String path) => readJson(path, InProgress.fromJson);

  /// Marks the record at [path] as alive at [now]: the session behind it
  /// just made an API call, so its prompt cache is warm.
  static void refresh(String path, DateTime now) {
    final record = load(path);
    if (record == null) return;
    InProgress(
      chain: record.chain,
      key: record.key,
      role: record.role,
      rung: record.rung,
      attempt: record.attempt,
      session: record.session,
      model: record.model,
      effort: record.effort,
      savedAt: now,
    ).save(path);
  }

  final String chain;

  /// The unit of work, e.g. `01-03/green`, `chain-gate`, `review/spec/S2-fix`.
  final String key;
  final String role;
  final int rung;
  final int attempt;
  final String session;
  final String model;
  final String effort;

  /// When the session last showed a sign of life; the prompt cache outlives
  /// that by minutes only. Null in a record written before it existed.
  final DateTime? savedAt;

  void save(String path) => writeAtomic(path, jsonEncode(toJson()));

  static void clear(String path) {
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
  }

  Map<String, Object?> toJson() => {
    'chain': chain,
    'key': key,
    'role': role,
    'rung': rung,
    'attempt': attempt,
    'session': session,
    'model': model,
    'effort': effort,
    if (savedAt != null) 'savedAt': savedAt!.toUtc().toIso8601String(),
  };
}
