import 'dart:async';

import 'job.dart';

/// A bounded pool: orders, waits and reports; it never looks inside a job.
class Scheduler {
  Scheduler({required this.jobs, Stopwatch Function()? stopwatch})
    : _stopwatch = stopwatch ?? Stopwatch.new;

  final int jobs;
  final Stopwatch Function() _stopwatch;

  /// Emits each outcome as its job ends; closes after the last.
  Stream<JobOutcome> run(List<Job> list) {
    final byId = {for (final j in list) j.id: j};
    for (final j in list) {
      for (final dep in j.after) {
        if (!byId.containsKey(dep)) {
          throw ArgumentError('Job ${j.id} waits on unknown job $dep');
        }
      }
    }
    _checkAcyclic(list, byId);

    final controller = StreamController<JobOutcome>();
    final pending = [...list]..sort(_compare);
    final status = <String, JobStatus>{};
    var running = 0;

    void emit(JobOutcome o) {
      status[o.id] = o.status;
      controller.add(o);
    }

    void pump() {
      var progressed = true;
      while (progressed) {
        progressed = false;
        for (final j in [...pending]) {
          if (j.after.any((d) => !status.containsKey(d))) continue;
          if (j.after.any((d) => status[d] != JobStatus.passed)) {
            pending.remove(j);
            emit(
              JobOutcome(
                id: j.id,
                status: JobStatus.skipped,
                output: '',
                elapsed: Duration.zero,
              ),
            );
            progressed = true;
            continue;
          }
          if (running >= jobs) continue;
          pending.remove(j);
          running++;
          _start(j).then((o) {
            running--;
            emit(o);
            pump();
          });
          progressed = true;
        }
      }
      if (pending.isEmpty && running == 0 && !controller.isClosed) {
        controller.close();
      }
    }

    scheduleMicrotask(pump);
    return controller.stream;
  }

  Future<JobOutcome> _start(Job j) async {
    final sw = _stopwatch()..start();
    try {
      final r = await j.run();
      return JobOutcome(
        id: j.id,
        status: r.ok ? JobStatus.passed : JobStatus.failed,
        output: r.output,
        elapsed: sw.elapsed,
      );
    } catch (e) {
      return JobOutcome(
        id: j.id,
        status: JobStatus.failed,
        output: '$e',
        elapsed: sw.elapsed,
      );
    }
  }

  static int _compare(Job a, Job b) {
    final ac = a.cost, bc = b.cost;
    if (ac == null && bc != null) return -1;
    if (ac != null && bc == null) return 1;
    if (ac != null && bc != null) {
      final c = bc.compareTo(ac);
      if (c != 0) return c;
    }
    return a.id.compareTo(b.id);
  }

  static void _checkAcyclic(List<Job> list, Map<String, Job> byId) {
    final state = <String, int>{}; // 1 visiting, 2 done
    void visit(String id) {
      if (state[id] == 2) return;
      if (state[id] == 1) throw ArgumentError('Dependency cycle at $id');
      state[id] = 1;
      for (final d in byId[id]!.after) {
        visit(d);
      }
      state[id] = 2;
    }

    for (final j in list) {
      visit(j.id);
    }
  }
}
