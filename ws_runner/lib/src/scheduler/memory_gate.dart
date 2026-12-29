/// Admits a job only when free memory holds it, its reserve, and every job
/// still ramping up: a job admitted within [rampUp] has not yet taken its
/// memory, so free memory alone would let a burst of jobs in at once. The
/// run's first job, started without asking, counts from construction.
class MemoryGate {
  MemoryGate({
    required this.jobBytes,
    required this.reserveBytes,
    required this.available,
    this.rampUp = const Duration(seconds: 45),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _ramping.add(_clock());
  }

  final int jobBytes;
  final int reserveBytes;
  final Duration rampUp;

  /// Reads the memory a new process can take now; `null` when unknown.
  final Future<int?> Function() available;
  final DateTime Function() _clock;
  final List<DateTime> _ramping = <DateTime>[];

  /// `Scheduler.admit`.
  Future<bool> admit() async {
    final int? free = await available();
    final DateTime now = _clock();
    _ramping.removeWhere((DateTime t) => now.difference(t) > rampUp);
    if (free != null &&
        free < reserveBytes + jobBytes * (_ramping.length + 1)) {
      return false;
    }
    _ramping.add(now);
    return true;
  }
}
