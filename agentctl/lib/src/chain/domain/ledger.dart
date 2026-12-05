import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/usage.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

export 'entities/ledger_row.dart';
export 'entities/usage.dart';

part 'ledger.freezed.dart';

class Ledger {
  Ledger(this.path, {required this.files, required this.clock});

  final String path;
  final FileStore files;
  final Clock clock;

  int skippedLines = 0;

  void record(LedgerRow row) => appendLine(
    path,
    jsonEncode(<String, Object?>{
      'ts': clock.now().toUtc().toIso8601String(),
      ...row.toJson(),
    }),
    files: files,
  );

  List<LedgerRow> rows() => _decode(LedgerRow.fromJson);

  Iterable<AgentRow> get agentRows => rows().whereType<AgentRow>();

  List<Map<String, Object?>> read() => _decode((Map<String, Object?> j) => j);

  List<T> _decode<T>(T Function(Map<String, Object?>) parse) {
    skippedLines = 0;
    if (!files.exists(path)) {
      return const <Never>[];
    }
    final List<T> records = <T>[];
    for (final String line in const LineSplitter().convert(
      files.read(path).orThrow(),
    )) {
      if (line.trim().isEmpty) {
        continue;
      }
      try {
        records.add(parse(jsonDecode(line) as Map<String, Object?>));
      } on FormatException {
        skippedLines++;
        // ignore: avoid_catching_errors
      } on TypeError {
        skippedLines++;
      }
    }
    return records;
  }

  Usage get usage =>
      agentRows.fold(const Usage(), (Usage sum, AgentRow r) => sum + r.usage);

  double get costUsd =>
      agentRows.fold(0, (double sum, AgentRow r) => sum + r.costUsd);

  int get sleptSeconds => rows().whereType<SleepRow>().fold(
    0,
    (int sum, SleepRow r) => sum + r.seconds,
  );
}

@Freezed(fromJson: false, toJson: false)
abstract class InProgress with _$InProgress {
  const factory InProgress({
    required String chain,

    required String key,
    required String role,
    required int rung,
    required int attempt,
    required String session,
    required String model,
    required String effort,

    DateTime? savedAt,
  }) = _InProgress;
  const InProgress._();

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

  static InProgress? load(
    String path, {
    required FileStore files,
    required Clock clock,
  }) => readJson(path, InProgress.fromJson, files: files, clock: clock);

  static void refresh(
    String path,
    DateTime now, {
    required FileStore files,
    required Clock clock,
  }) {
    final InProgress? record = load(path, files: files, clock: clock);
    if (record == null) {
      return;
    }
    record.copyWith(savedAt: now).save(path, files: files);
  }

  void save(String path, {required FileStore files}) =>
      writeAtomic(path, jsonEncode(toJson()), files: files);

  static void clear(String path, {required FileStore files}) =>
      files.delete(path).orThrow();

  Map<String, Object?> toJson() => <String, Object?>{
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
