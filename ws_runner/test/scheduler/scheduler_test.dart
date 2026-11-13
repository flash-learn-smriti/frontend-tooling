import 'dart:async';

import 'package:fuzz_support/fuzz_support.dart';
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

/// Lets the event loop settle so every job that can start has started.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class Probe {
  final started = <String>[];
  final completers = <String, Completer<JobResult>>{};
  int running = 0;
  int peak = 0;

  Job job(String id, {Set<String> after = const {}, Duration? cost}) {
    return Job(
      id: id,
      after: after,
      cost: cost,
      run: () {
        started.add(id);
        running++;
        if (running > peak) peak = running;
        final c = completers[id] = Completer<JobResult>();
        return c.future.whenComplete(() => running--);
      },
    );
  }

  void finish(String id, {bool ok = true, String output = ''}) =>
      completers[id]!.complete(JobResult(ok: ok, output: output));
}

void main() {
  fuzzProperty(
    'peak running jobs is min(jobs, count) and each job runs once',
    combine2(integer(min: 1, max: 40), integer(min: 1, max: 8)),
    (pair) async {
      final (count, jobs) = pair;
      final probe = Probe();
      final list = [for (var i = 0; i < count; i++) probe.job('j$i')];
      final done = Scheduler(jobs: jobs).run(list).toList();
      for (var i = 0; i < count; i++) {
        await settle();
        final pending = probe.completers.keys
            .where((k) => !probe.completers[k]!.isCompleted)
            .toList();
        expect(pending.length, lessThanOrEqualTo(jobs));
        probe.finish(pending.first);
      }
      final outcomes = await done;
      expect(probe.peak, count < jobs ? count : jobs);
      expect(probe.started.toSet().length, count);
      expect(outcomes.length, count);
    },
    shrink: false,
  );

  test(
    'starts untimed jobs first, then the longest cost, ties by id',
    () async {
      final probe = Probe();
      final list = [
        probe.job('b', cost: const Duration(seconds: 5)),
        probe.job('a', cost: const Duration(seconds: 5)),
        probe.job('c', cost: const Duration(seconds: 9)),
        probe.job('z'),
      ];
      final done = Scheduler(jobs: 1).run(list).toList();
      for (var i = 0; i < 4; i++) {
        await settle();
        probe.finish(probe.started.last);
      }
      await done;
      expect(probe.started, ['z', 'c', 'a', 'b']);
    },
  );

  test('starts a job only after every job in its after set finished', () async {
    final probe = Probe();
    final list = [
      probe.job('a'),
      probe.job('b'),
      probe.job('c', after: {'a', 'b'}),
    ];
    final done = Scheduler(jobs: 4).run(list).toList();
    await settle();
    expect(probe.started, ['a', 'b']);
    probe.finish('a');
    await settle();
    expect(probe.started, ['a', 'b']);
    probe.finish('b');
    await settle();
    expect(probe.started, ['a', 'b', 'c']);
    probe.finish('c');
    await done;
  });

  test(
    'skips a job whose dependency failed and still runs unrelated jobs',
    () async {
      final probe = Probe();
      final list = [
        probe.job('a'),
        probe.job('b', after: {'a'}),
        probe.job('c', after: {'b'}),
        probe.job('d'),
      ];
      final done = Scheduler(jobs: 4).run(list).toList();
      await settle();
      probe.finish('a', ok: false, output: 'boom');
      probe.finish('d');
      final outcomes = {for (final o in await done) o.id: o};
      expect(outcomes['a']!.status, JobStatus.failed);
      expect(outcomes['b']!.status, JobStatus.skipped);
      expect(outcomes['c']!.status, JobStatus.skipped);
      expect(outcomes['b']!.output, '');
      expect(outcomes['b']!.elapsed, Duration.zero);
      expect(outcomes['d']!.status, JobStatus.passed);
      expect(probe.started, isNot(contains('b')));
    },
  );

  test('emits each outcome when its job ends, with its whole output', () async {
    final probe = Probe();
    final list = [probe.job('a'), probe.job('b')];
    final seen = <JobOutcome>[];
    final sub = Scheduler(jobs: 2).run(list).listen(seen.add);
    await settle();
    probe.finish('b', output: 'line1\nline2');
    await settle();
    expect(seen.map((o) => o.id), ['b']);
    expect(seen.single.output, 'line1\nline2');
    expect(seen.single.status, JobStatus.passed);
    probe.finish('a');
    await sub.asFuture<void>();
    expect(seen.map((o) => o.id), ['b', 'a']);
  });

  test(
    'a job that throws is a failed outcome carrying the error text',
    () async {
      final scheduler = Scheduler(jobs: 1);
      final outcomes = await scheduler.run([
        Job(id: 'x', run: () async => throw StateError('kaput')),
      ]).toList();
      expect(outcomes.single.status, JobStatus.failed);
      expect(outcomes.single.output, contains('kaput'));
    },
  );

  test('an unknown after id or a cycle is an ArgumentError', () {
    final probe = Probe();
    expect(
      () => Scheduler(jobs: 1).run([
        probe.job('a', after: {'q'}),
      ]),
      throwsArgumentError,
    );
    expect(
      () => Scheduler(jobs: 1).run([
        probe.job('a', after: {'b'}),
        probe.job('b', after: {'a'}),
      ]),
      throwsArgumentError,
    );
  });

  test('defaultJobs and perPackageConcurrency give 1/1, 2/2, 4/2 and 8/2', () {
    final got = [
      for (final c in [1, 4, 8, 16])
        (defaultJobs(c), perPackageConcurrency(c, defaultJobs(c))),
    ];
    expect(got, [(1, 1), (2, 2), (4, 2), (8, 2)]);
  });
}
