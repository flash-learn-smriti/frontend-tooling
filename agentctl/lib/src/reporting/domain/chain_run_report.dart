import 'package:agentctl/src/reporting/domain/run_stats.dart';

class ChainRunReport {
  const ChainRunReport({
    required this.costTable,
    required this.failures,
    this.review = const <String, ReviewTally>{},
    this.gateFailuresPath,
  });

  final String costTable;
  final List<RunFailure> failures;
  final Map<String, ReviewTally> review;
  final String? gateFailuresPath;
}

class RunFailure {
  RunFailure({
    required this.kind,
    required this.where,
    required this.gate,
    required this.cause,
  });

  final String kind;

  final String where;

  final String gate;

  final String cause;
  String lastCause = '';
  int count = 1;
}
