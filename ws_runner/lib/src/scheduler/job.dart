/// What a finished job produced.
class JobResult {
  const JobResult({required this.ok, required this.output});

  final bool ok;
  final String output;
}

/// A unit of work: [run] is opaque to the scheduler.
class Job {
  Job({
    required this.id,
    required this.run,
    this.after = const <String>{},
    this.cost,
  });

  final String id;
  final Future<JobResult> Function() run;

  /// Ids of jobs that must finish (and pass) before this one starts.
  final Set<String> after;

  /// Expected duration; `null` means unknown and starts first.
  final Duration? cost;
}

enum JobStatus { passed, failed, skipped }

class JobOutcome {
  const JobOutcome({
    required this.id,
    required this.status,
    required this.output,
    required this.elapsed,
  });

  final String id;
  final JobStatus status;
  final String output;
  final Duration elapsed;
}
