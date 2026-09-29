import 'dart:convert';
import 'dart:io';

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

  void append(Map<String, Object?> record) {
    final file = File(path)..parent.createSync(recursive: true);
    file.writeAsStringSync(
      '${jsonEncode({'ts': DateTime.now().toUtc().toIso8601String(), ...record})}\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  List<Map<String, Object?>> read() {
    final file = File(path);
    if (!file.existsSync()) return const [];
    return [
      for (final line in file.readAsLinesSync())
        if (line.trim().isNotEmpty) jsonDecode(line) as Map<String, Object?>,
    ];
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
  );

  static InProgress? load(String path) {
    final f = File(path);
    if (!f.existsSync()) return null;
    try {
      return InProgress.fromJson(
        jsonDecode(f.readAsStringSync()) as Map<String, Object?>,
      );
    } on FormatException {
      return null;
    }
  }

  final String chain;

  /// The unit of work, e.g. `01-03/green`, `goal/G1`, `review/spec/S2-fix`.
  final String key;
  final String role;
  final int rung;
  final int attempt;
  final String session;
  final String model;
  final String effort;

  void save(String path) => (File(path)..parent.createSync(recursive: true))
      .writeAsStringSync(jsonEncode(toJson()));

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
  };
}
