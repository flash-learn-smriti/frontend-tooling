import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:test/test.dart';

const List<String> _kFiles = <String>['test/stamp_test.dart'];

const MutationHunk _kClock = MutationHunk(
  file: 'packages/demo/lib/stamp.dart',
  header: '@@ -3,1 +3,1 @@',
  removed: <String>['  final DateTime at = DateTime.now();'],
  added: <String>['  final DateTime at = clock.now();'],
);

const MutationHunk _kGuard = MutationHunk(
  file: 'packages/demo/lib/guard.dart',
  header: '@@ -9,0 +9,3 @@',
  removed: <String>[],
  added: <String>['  if (x == null) {', '    return;', '  }'],
);

class _Tree implements ScratchTree {
  _Tree(this.path, this.hash, this.log);

  @override
  final String path;
  @override
  final String hash;
  final List<String> log;

  @override
  Future<void> dispose() async => log.add('dispose:$path');
}

class _Reverter implements HunkReverter {
  _Reverter(this.log, this.hashFor);

  final List<String> log;
  final String Function(MutationHunk) hashFor;
  final List<MutationHunk> reverted = <MutationHunk>[];

  @override
  Future<ScratchTree> revert(MutationHunk hunk) async {
    reverted.add(hunk);
    final String hash = hashFor(hunk);
    log.add('revert:$hash');
    return _Tree('/scratch/$hash', hash, log);
  }
}

class _Runner implements StepTestRunner {
  _Runner(this.log, this.passesFor, {this.failureKind});

  final List<String> log;
  final bool Function(String path) passesFor;
  final TestFailureKind? failureKind;
  final List<String> ran = <String>[];
  final List<List<String>> files = <List<String>>[];

  @override
  Future<StepTestResult> run(String treePath, List<String> testFiles) async {
    ran.add(treePath);
    files.add(testFiles);
    log.add('run:$treePath');
    if (passesFor(treePath)) {
      return const StepTestResult.passed();
    }
    return StepTestResult.failed(failureKind ?? TestFailureKind.assertion);
  }
}

void main() {
  late List<String> log;

  setUp(() => log = <String>[]);

  MutationGate gate(_Reverter r, _Runner t) =>
      MutationGate(reverter: r, runner: t);

  test('tests still green after the revert: the hunk survived', () async {
    final _Reverter r = _Reverter(log, (_) => 'h1');
    final _Runner t = _Runner(log, (_) => true);

    final MutantVerdict v = await gate(r, t).check(_kClock, testFiles: _kFiles);

    expect(v, MutantVerdict.survived);
    expect(t.ran, <String>['/scratch/h1']);
    expect(r.reverted, <MutationHunk>[_kClock]);
  });

  test('tests red after the revert: the hunk was killed', () async {
    final _Reverter r = _Reverter(log, (_) => 'h1');
    final _Runner t = _Runner(log, (_) => false);

    final MutantVerdict v = await gate(r, t).check(_kGuard, testFiles: _kFiles);

    expect(v, MutantVerdict.killed);
    expect(t.ran, <String>['/scratch/h1']);
    expect(r.reverted, <MutationHunk>[_kGuard]);
  });

  test('identical reverted tree hits the cache and skips the tests', () async {
    final _Reverter r = _Reverter(log, (_) => 'same');
    final _Runner t = _Runner(log, (_) => true);
    final MutationGate g = gate(r, t);

    final MutantVerdict first = await g.check(_kClock, testFiles: _kFiles);
    final MutantVerdict second = await g.check(_kGuard, testFiles: _kFiles);

    expect(first, MutantVerdict.survived);
    expect(second, MutantVerdict.survived);
    expect(t.ran, hasLength(1));
    expect(r.reverted, <MutationHunk>[_kClock, _kGuard]);
  });

  test('a cached killed verdict is replayed as killed', () async {
    final _Reverter r = _Reverter(log, (_) => 'same');
    final _Runner t = _Runner(log, (_) => false);
    final MutationGate g = gate(r, t);

    await g.check(_kClock, testFiles: _kFiles);
    final MutantVerdict again = await g.check(_kClock, testFiles: _kFiles);

    expect(again, MutantVerdict.killed);
    expect(t.ran, hasLength(1));
  });

  test('different reverted trees each run the tests', () async {
    final _Reverter r = _Reverter(
      log,
      (MutationHunk h) => h == _kClock ? 'a' : 'b',
    );
    final _Runner t = _Runner(log, (String p) => p.endsWith('/b'));
    final MutationGate g = gate(r, t);

    final MutantVerdict first = await g.check(_kClock, testFiles: _kFiles);
    final MutantVerdict second = await g.check(_kGuard, testFiles: _kFiles);

    expect(first, MutantVerdict.killed);
    expect(second, MutantVerdict.survived);
    expect(t.ran, <String>['/scratch/a', '/scratch/b']);
  });

  test(
    'scratch tree is disposed after the run, tests before dispose',
    () async {
      final _Reverter r = _Reverter(log, (_) => 'h1');
      final _Runner t = _Runner(log, (_) => true);

      await gate(r, t).check(_kClock, testFiles: _kFiles);

      expect(log, <String>[
        'revert:h1',
        'run:/scratch/h1',
        'dispose:/scratch/h1',
      ]);
    },
  );

  test('scratch tree is disposed on a cache hit too', () async {
    final _Reverter r = _Reverter(log, (_) => 'same');
    final _Runner t = _Runner(log, (_) => true);
    final MutationGate g = gate(r, t);

    await g.check(_kClock, testFiles: _kFiles);
    log.clear();
    await g.check(_kClock, testFiles: _kFiles);

    expect(log, <String>['revert:same', 'dispose:/scratch/same']);
  });

  test('scratch tree is disposed when the test run throws', () async {
    final _Reverter r = _Reverter(log, (_) => 'h1');
    final _Runner t = _Runner(log, (_) => throw StateError('runner died'));

    await expectLater(
      gate(r, t).check(_kClock, testFiles: _kFiles),
      throwsStateError,
    );

    expect(log, contains('dispose:/scratch/h1'));
  });

  test('a throwing run is not cached', () async {
    final _Reverter r = _Reverter(log, (_) => 'h1');
    int calls = 0;
    final _Runner t = _Runner(log, (_) {
      calls++;
      if (calls == 1) {
        throw StateError('boom');
      }
      return true;
    });
    final MutationGate g = gate(r, t);

    await expectLater(g.check(_kClock, testFiles: _kFiles), throwsStateError);
    final MutantVerdict v = await g.check(_kClock, testFiles: _kFiles);

    expect(v, MutantVerdict.survived);
    expect(t.ran, hasLength(2));
  });

  test(
    'a compile failure in the reverted tree is unbuildable, not killed',
    () async {
      final _Reverter r = _Reverter(log, (_) => 'h1');
      final _Runner t = _Runner(
        log,
        (_) => false,
        failureKind: TestFailureKind.compile,
      );

      final MutantVerdict v = await gate(
        r,
        t,
      ).check(_kClock, testFiles: _kFiles);

      expect(v, MutantVerdict.unbuildable);
      expect(v, isNot(MutantVerdict.killed));
      expect(v, isNot(MutantVerdict.survived));
    },
  );

  test('an assertion failure is killed, not unbuildable', () async {
    final _Reverter r = _Reverter(log, (_) => 'h1');
    final _Runner t = _Runner(
      log,
      (_) => false,
      failureKind: TestFailureKind.assertion,
    );

    expect(
      await gate(r, t).check(_kClock, testFiles: _kFiles),
      MutantVerdict.killed,
    );
  });

  test('a cached unbuildable verdict is replayed without rerunning', () async {
    final _Reverter r = _Reverter(log, (_) => 'same');
    final _Runner t = _Runner(
      log,
      (_) => false,
      failureKind: TestFailureKind.compile,
    );
    final MutationGate g = gate(r, t);

    await g.check(_kClock, testFiles: _kFiles);
    final MutantVerdict again = await g.check(_kGuard, testFiles: _kFiles);

    expect(again, MutantVerdict.unbuildable);
    expect(t.ran, hasLength(1));
  });

  test('the runner gets only the step test files it is given', () async {
    final _Reverter r = _Reverter(log, (_) => 'h1');
    final _Runner t = _Runner(log, (_) => true);

    await gate(r, t).check(_kClock, testFiles: _kFiles);

    expect(t.files, <List<String>>[_kFiles]);
  });

  test(
    'no step test files: the hunk survives without a revert or a run',
    () async {
      final _Reverter r = _Reverter(log, (_) => 'h1');
      final _Runner t = _Runner(log, (_) => false);

      final MutantVerdict v = await gate(
        r,
        t,
      ).check(_kClock, testFiles: const <String>[]);

      expect(v, MutantVerdict.survived);
      expect(r.reverted, isEmpty);
      expect(t.ran, isEmpty);
    },
  );

  test(
    'the same tree under other test files is not served from the cache',
    () async {
      final _Reverter r = _Reverter(log, (_) => 'h1');
      final _Runner t = _Runner(log, (_) => true);
      final MutationGate g = gate(r, t);

      await g.check(_kClock, testFiles: _kFiles);
      await g.check(_kClock, testFiles: const <String>['test/other_test.dart']);

      expect(t.ran, hasLength(2));
    },
  );
}
