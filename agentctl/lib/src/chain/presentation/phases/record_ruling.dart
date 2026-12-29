import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';

class DisputeVerdict {
  const DisputeVerdict({
    required this.step,
    required this.dispute,
    required this.verdict,
  });

  final String step;
  final Map<String, Object?> dispute;
  final Map<String, Object?> verdict;
}

Map<String, Object?> recordRuling({
  required Ledger ledger,
  required RunRecords records,
  required Map<String, Object?> disputes,
  required DisputeVerdict ruling,
}) {
  final String step = ruling.step;
  ledger.record(
    LedgerRow.ruling(step: step, verdict: '${ruling.verdict['verdict']}'),
  );
  final Map<String, Object?> saved = <String, Object?>{
    'dispute': ruling.dispute,
    'ruling': ruling.verdict,
  };
  disputes[step] = <dynamic>[
    ...((disputes[step] as List<Object?>?) ?? const <dynamic>[]),
    saved,
  ];
  records.saveDisputes(disputes);
  return saved;
}
