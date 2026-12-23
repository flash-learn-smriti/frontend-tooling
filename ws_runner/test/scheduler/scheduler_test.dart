import 'dart:async';
import 'dart:math';

import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/seeded_property.dart';

Future<void> settle() async {
  for (int i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class Probe {
  final List<String> started = <String>[];
  final Map<String, Completer<JobResult>> completers =
      <String, Completer<JobResult>>{};
  int running = 0;
  int peak = 0;

  Job job(String id, {Set<String> after = const <String>{}, Duration? cost}) {
    return Job(
      id: id,
      after: after,
      cost: cost,
      run: () {
        started.add(id);
        running++;
        if (running > peak) {
          peak = running;
        }
        final Completer<JobResult> c = completers[id] = Completer<JobResult>();
        return c.future.whenComplete(() => running--);
      },
    );
  }

  void finish(String id, {bool ok = true, String output = ''}) =>
      completers[id]!.complete(JobResult(ok: ok, output: output));
}

void main() {
  seededProperty(
    'peak running jobs is min(jobs, count) and each job runs once',
    (Random r) => (intIn(r, 1, 40), intIn(r, 1, 8)),
    ((int, int) pair) async {
      final (int count, int jobs) = pair;
      final Probe probe = Probe();
      final List<Job> list = <Job>[
        for (int i = 0; i < count; i++) probe.job('j$i'),
      ];
      final Future<List<JobOutcome>> done = Scheduler(jobs: jobs)
          .run(list)
          .toList();
      for (int i = 0; i < count; i++) {
        await settle();
        final List<String> pending = probe.completers.keys
            .where((String k) => !probe.completers[k]!.isCompleted)
            .toList();
        expect(pending.length, lessThanOrEqualTo(jobs));
        probe.finish(pending.first);
      }
      final List<JobOutcome> outcomes = await done;
      expect(probe.peak, count < jobs ? count : jobs);
      expect(probe.started.toSet().length, count);
      expect(outcomes.length, count);
    },
  );

  test(
    'starts untimed jobs first, then the longest cost, ties by id',
    () async {
      final Probe probe = Probe();
      final List<Job> list = <Job>[
        probe.job('b', cost: const Duration(seconds: 5)),
        probe.job('a', cost: const Duration(seconds: 5)),
        probe.job('c', cost: const Duration(seconds: 9)),
        probe.job('z'),
      ];
      final Future<List<JobOutcome>> done = Scheduler(jobs: 1)
          .run(list)
          .toList();
      for (int i = 0; i < 4; i++) {
        await settle();
        probe.finish(probe.started.last);
      }
      await done;
      expect(probe.started, <String>['z', 'c', 'a', 'b']);
    },
  );

  test('starts a job only after every job in its after set finished', () async {
    final Probe probe = Probe();
    final List<Job> list = <Job>[
      probe.job('a'),
      probe.job('b'),
      probe.job('c', after: <String>{'a', 'b'}),
    ];
    final Future<List<JobOutcome>> done = Scheduler(jobs: 4).run(list).toList();
    await settle();
    expect(probe.started, <String>['a', 'b']);
    probe.finish('a');
    await settle();
    expect(probe.started, <String>['a', 'b']);
    probe.finish('b');
    await settle();
    expect(probe.started, <String>['a', 'b', 'c']);
    probe.finish('c');
    await done;
  });

  test(
    'skips a job whose dependency failed and still runs unrelated jobs',
    () async {
      final Probe probe = Probe();
      final List<Job> list = <Job>[
        probe.job('a'),
        probe.job('b', after: <String>{'a'}),
        probe.job('c', after: <String>{'b'}),
        probe.job('d'),
      ];
      final Future<List<JobOutcome>> done = Scheduler(jobs: 4)
          .run(list)
          .toList();
      await settle();
      probe
        ..finish('a', ok: false, output: 'boom')
        ..finish('d');
      final Map<String, JobOutcome> outcomes = <String, JobOutcome>{
        for (final JobOutcome o in await done) o.id: o,
      };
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
    final Probe probe = Probe();
    final List<Job> list = <Job>[probe.job('a'), probe.job('b')];
    final List<JobOutcome> seen = <JobOutcome>[];
    final StreamSubscription<JobOutcome> sub = Scheduler(jobs: 2)
        .run(list)
        .listen(seen.add);
    addTearDown(sub.cancel);
    await settle();
    probe.finish('b', output: 'line1\nline2');
    await settle();
    expect(seen.map((JobOutcome o) => o.id), <String>['b']);
    expect(seen.single.output, 'line1\nline2');
    expect(seen.single.status, JobStatus.passed);
    probe.finish('a');
    await sub.asFuture<void>();
    expect(seen.map((JobOutcome o) => o.id), <String>['b', 'a']);
  });

  test(
    'a job that throws is a failed outcome carrying the error text',
    () async {
      final Scheduler scheduler = Scheduler(jobs: 1);
      final List<JobOutcome> outcomes = await scheduler.run(<Job>[
        Job(id: 'x', run: () async => throw StateError('kaput')),
      ]).toList();
      expect(outcomes.single.status, JobStatus.failed);
      expect(outcomes.single.output, contains('kaput'));
    },
  );

  test('an unknown after id or a cycle is an ArgumentError', () {
    final Probe probe = Probe();
    expect(
      () => Scheduler(jobs: 1).run(<Job>[
        probe.job('a', after: <String>{'q'}),
      ]),
      throwsArgumentError,
    );
    expect(
      () => Scheduler(jobs: 1).run(<Job>[
        probe.job('a', after: <String>{'b'}),
        probe.job('b', after: <String>{'a'}),
      ]),
      throwsArgumentError,
    );
  });

  group('admit', () {
    test(
      'asks before each job beyond the first, never for the first',
      () async {
        final Probe probe = Probe();
        int asked = 0;
        final Future<List<JobOutcome>> done = Scheduler(
          jobs: 3,
          admit: () async {
            asked++;
            return true;
          },
        ).run(<Job>[probe.job('a'), probe.job('b'), probe.job('c')]).toList();
        await settle();
        expect(probe.started, <String>['a', 'b', 'c']);
        expect(asked, 2);
        probe
          ..finish('a')
          ..finish('b')
          ..finish('c');
        await done;
      },
    );

    test('holds further jobs while refused and retries until let in', () async {
      final Probe probe = Probe();
      bool open = false;
      final Future<List<JobOutcome>> done = Scheduler(
        jobs: 2,
        admit: () async => open,
        retry: Duration.zero,
      ).run(<Job>[probe.job('a'), probe.job('b')]).toList();
      await settle();
      expect(probe.started, <String>['a']);
      open = true;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await settle();
      expect(probe.started, <String>['a', 'b']);
      probe
        ..finish('a')
        ..finish('b');
      await done;
    });

    test('runs the next job alone once the running ones end', () async {
      final Probe probe = Probe();
      final Future<List<JobOutcome>> done = Scheduler(
        jobs: 2,
        admit: () async => false,
        retry: const Duration(hours: 1),
      ).run(<Job>[probe.job('a'), probe.job('b')]).toList();
      await settle();
      expect(probe.started, <String>['a']);
      probe.finish('a');
      await settle();
      expect(probe.started, <String>['a', 'b']);
      probe.finish('b');
      expect((await done).length, 2);
    });
  });

  test('defaultJobs and perPackageConcurrency give 1/1, 2/2, 4/2 and 8/2', () {
    final List<(int, int)> got = <(int, int)>[
      for (final int c in <int>[1, 4, 8, 16])
        (defaultJobs(c), perPackageConcurrency(c, defaultJobs(c))),
    ];
    expect(got, <(int, int)>[(1, 1), (2, 2), (4, 2), (8, 2)]);
  });
}
