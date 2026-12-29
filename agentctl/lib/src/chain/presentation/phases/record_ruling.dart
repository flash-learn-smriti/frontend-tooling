import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';

Map<String, Object?> recordRuling({
  required Ledger ledger,
  required RunRecords records,
  required Map<String, Object?> disputes,
  required String step,
  required Map<String, Object?> dispute,
  required Map<String, Object?> verdict,
}) {
  ledger.record(LedgerRow.ruling(step: step, verdict: '${verdict['verdict']}'));
  final Map<String, Object?> saved = <String, Object?>{
    'dispute': dispute,
    'ruling': verdict,
  };
  disputes[step] = <dynamic>[
    ...((disputes[step] as List<Object?>?) ?? const <dynamic>[]),
    saved,
  ];
  records.saveDisputes(disputes);
  return saved;
}
