import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../chain/domain/entities/ledger_row.dart';
import '../chain/domain/entities/usage.dart';
import 'state_file.dart';

export '../chain/domain/entities/ledger_row.dart';
export '../chain/domain/entities/usage.dart';

part 'ledger.freezed.dart';

/// Append-only JSONL log of every agent run and gate of one chain on this
/// machine. Git trailers, not the ledger, decide what is done.
class Ledger {
  Ledger(
    this.path, {
    this.files = const IoFileStore(),
    this.clock = const SystemClock(),
  });

  final String path;
  final FileStore files;
  final Clock clock;

  /// Lines the last [read] could not decode: a kill mid-append leaves a
  /// half line, and a ledger is worth reading around it.
  int skippedLines = 0;

  void record(LedgerRow row) => appendLine(
    path,
    jsonEncode({'ts': clock.now().toUtc().toIso8601String(), ...row.toJson()}),
    files: files,
  );

  List<LedgerRow> rows() => _decode(LedgerRow.fromJson);

  Iterable<AgentRow> get agentRows => rows().whereType<AgentRow>();

  List<Map<String, Object?>> read() => _decode((j) => j);

  List<T> _decode<T>(T Function(Map<String, Object?>) parse) {
    skippedLines = 0;
    if (!files.exists(path)) return const [];
    final records = <T>[];
    for (final line in const LineSplitter().convert(
      files.read(path).orThrow(),
    )) {
      if (line.trim().isEmpty) continue;
      try {
        records.add(parse(jsonDecode(line) as Map<String, Object?>));
      } on FormatException {
        skippedLines++;
      } on TypeError {
        skippedLines++;
      }
    }
    return records;
  }

  Usage get usage => agentRows.fold(const Usage(), (sum, r) => sum + r.usage);

  double get costUsd => agentRows.fold(0, (sum, r) => sum + r.costUsd);

  int get sleptSeconds =>
      rows().whereType<SleepRow>().fold(0, (sum, r) => sum + r.seconds);
}

/// What was running when the orchestrator last stopped, so a re-run resumes
/// the same agent session instead of starting over.
@Freezed(fromJson: false, toJson: false)
abstract class InProgress with _$InProgress {
  const InProgress._();

  const factory InProgress({
    required String chain,

    /// The unit of work, e.g. `01-03/green`, `chain-gate`, `review/spec/S2-fix`.
    required String key,
    required String role,
    required int rung,
    required int attempt,
    required String session,
    required String model,
    required String effort,

    /// When the session last showed a sign of life; the prompt cache outlives
    /// that by minutes only. Null in a record written before it existed.
    DateTime? savedAt,
  }) = _InProgress;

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
  static InProgress? load(
    String path, {
    FileStore files = const IoFileStore(),
    Clock clock = const SystemClock(),
  }) => readJson(path, InProgress.fromJson, files: files, clock: clock);

  /// Marks the record at [path] as alive at [now]: the session behind it
  /// just made an API call, so its prompt cache is warm.
  static void refresh(
    String path,
    DateTime now, {
    FileStore files = const IoFileStore(),
    Clock clock = const SystemClock(),
  }) {
    final record = load(path, files: files, clock: clock);
    if (record == null) return;
    record.copyWith(savedAt: now).save(path, files: files);
  }

  void save(String path, {FileStore files = const IoFileStore()}) =>
      writeAtomic(path, jsonEncode(toJson()), files: files);

  static void clear(String path, {FileStore files = const IoFileStore()}) =>
      files.delete(path).orThrow();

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
