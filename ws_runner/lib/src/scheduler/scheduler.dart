import 'dart:async';

import 'package:ws_runner/src/scheduler/job.dart';

// quality-ignore: computational-isolation — pump must gate each job, record its skip and emit it in one ordered pass

/// A bounded pool: orders, waits and reports; it never looks inside a job.
class Scheduler {
  Scheduler({
    required this.jobs,
    this.admit,
    this.retry = const Duration(seconds: 2),
    Stopwatch Function()? stopwatch,
  }) : _stopwatch = stopwatch ?? Stopwatch.new;

  final int jobs;

  /// Asked before a job starts while another runs; `false` holds it and asks
  /// again after [retry] or when a job ends. A lone job always starts.
  final Future<bool> Function()? admit;
  final Duration retry;
  final Stopwatch Function() _stopwatch;

  /// Emits each outcome as its job ends; closes after the last.
  Stream<JobOutcome> run(List<Job> list) {
    final Map<String, Job> byId = <String, Job>{
      for (final Job j in list) j.id: j,
    };
    for (final Job j in list) {
      for (final String dep in j.after) {
        if (!byId.containsKey(dep)) {
          throw ArgumentError('Job ${j.id} waits on unknown job $dep');
        }
      }
    }
    _checkAcyclic(list, byId);

    final StreamController<JobOutcome> controller =
        StreamController<JobOutcome>();
    final List<Job> pending = <Job>[...list]..sort(_compare);
    final Map<String, JobStatus> status = <String, JobStatus>{};
    int running = 0;
    bool asking = false;
    bool admitted = false;
    Timer? again;

    void emit(JobOutcome o) {
      status[o.id] = o.status;
      controller.add(o);
    }

    late void Function() pump;

    bool mayStart() {
      final Future<bool> Function()? gate = admit;
      if (gate == null || running == 0 || admitted) {
        admitted = false;
        return true;
      }
      if (!asking) {
        asking = true;
        gate().then((bool ok) {
          asking = false;
          if (ok) {
            admitted = true;
            pump();
          } else {
            again?.cancel();
            again = Timer(retry, pump);
          }
        });
      }
      return false;
    }

    pump = () {
      bool progressed = true;
      while (progressed) {
        progressed = false;
        for (final Job j in <Job>[...pending]) {
          if (j.after.any((String d) => !status.containsKey(d))) {
            continue;
          }
          if (j.after.any((String d) => status[d] != JobStatus.passed)) {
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
          if (running >= jobs || !mayStart()) {
            continue;
          }
          pending.remove(j);
          running++;
          _start(j).then((JobOutcome o) {
            running--;
            emit(o);
            pump();
          });
          progressed = true;
        }
      }
      if (pending.isEmpty && running == 0 && !controller.isClosed) {
        again?.cancel();
        controller.close();
      }
    };

    scheduleMicrotask(pump);
    return controller.stream;
  }

  Future<JobOutcome> _start(Job j) async {
    final Stopwatch sw = _stopwatch()..start();
    try {
      final JobResult r = await j.run();
      return JobOutcome(
        id: j.id,
        status: r.ok ? JobStatus.passed : JobStatus.failed,
        output: r.output,
        elapsed: sw.elapsed,
      );
    } on Object catch (e) {
      return JobOutcome(
        id: j.id,
        status: JobStatus.failed,
        output: '$e',
        elapsed: sw.elapsed,
      );
    }
  }

  static int _compare(Job a, Job b) {
    final Duration? ac = a.cost;
    final Duration? bc = b.cost;
    if (ac == null && bc != null) {
      return -1;
    }
    if (ac != null && bc == null) {
      return 1;
    }
    if (ac != null && bc != null) {
      final int c = bc.compareTo(ac);
      if (c != 0) {
        return c;
      }
    }
    return a.id.compareTo(b.id);
  }

  static void _checkAcyclic(List<Job> list, Map<String, Job> byId) {
    final Map<String, int> state = <String, int>{};
    void visit(String id) {
      if (state[id] == 2) {
        return;
      }
      if (state[id] == 1) {
        throw ArgumentError('Dependency cycle at $id');
      }
      state[id] = 1;
      for (final String d in byId[id]!.after) {
        visit(d);
      }
      state[id] = 2;
    }

    for (final Job j in list) {
      visit(j.id);
    }
  }
}
