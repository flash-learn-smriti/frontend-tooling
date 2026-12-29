import 'dart:io';

import 'package:agentctl/src/chain/presentation/phases/mutation_phase.dart';
import 'package:agentctl/src/chain/presentation/phases/mutation_survivors_impl.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/data/hunk_reverter.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/data/cp_tree_copier.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kLib = 'packages/demo/lib/stamp.dart';
const String _kGenerated = 'packages/demo/lib/stamp.${'g'}.dart';
const String _kGuard = 'packages/demo/lib/guard.dart';
const String _kTestFile = 'packages/demo/test/stamp_test.dart';

String _diff(String file, String removed, String added) =>
    '''
diff --git a/$file b/$file
--- a/$file
+++ b/$file
@@ -3,1 +3,1 @@
-$removed
+$added
''';

final String _kLibDiff = _diff(
  _kLib,
  '  final DateTime at = DateTime.now();',
  '  final DateTime at = clock.now();',
);
final String _kGuardDiff = _diff(_kGuard, '  a();', '  b();');
final String _kGenDiff = _diff(_kGenerated, '  var a = 1;', '  var a = 2;');
final String _kTestDiff = _diff(
  _kTestFile,
  '  expect(a, 1);',
  '  expect(a, 2);',
);
final String _kConstDiff = _diff(
  'packages/demo/lib/limits.dart',
  '  static const int max = 3;',
  '  static const int max = 4;',
);

TrailerCommit _commit(
  String sha, {
  required String chain,
  required String step,
}) => TrailerCommit(sha, 'subject', <String, String>{
  'Topic': 'topic',
  'Chain': chain,
  'Step': step,
  'Phase': 'green',
});

class _Runner implements StepTestRunner {
  _Runner(this.green);

  final bool Function(String path) green;
  final List<List<String>> files = <List<String>>[];

  @override
  Future<StepTestResult> run(String treePath, List<String> testFiles) async {
    files.add(testFiles);
    return green(treePath)
        ? const StepTestResult.passed()
        : const StepTestResult.failed(TestFailureKind.assertion);
  }
}

class _Tree implements ScratchTree {
  _Tree(this.path, this.hash);

  @override
  final String path;
  @override
  final String hash;

  @override
  Future<void> dispose() async {}
}

class _Reverter implements HunkReverter {
  @override
  Future<ScratchTree> revert(MutationHunk hunk) async {
    final String h = hunk.file;
    return _Tree('/scratch/$h', h);
  }
}

void main() {
  late MockGitRepositoryInterface git;
  late StepLibDiff diff;

  void commits(Map<String, (TrailerCommit, String)> byCommit) {
    when(() => git.commitsOn(any())).thenAnswer(
      (_) async => right(<TrailerCommit>[
        for (final (TrailerCommit c, String _) in byCommit.values) c,
      ]),
    );
    when(() => git.out(any())).thenAnswer((Invocation i) async {
      final List<String> args = i.positionalArguments.first as List<String>;
      for (final MapEntry<String, (TrailerCommit, String)> e
          in byCommit.entries) {
        if (args.contains(e.key)) {
          return right(e.value.$2);
        }
      }
      return left(Failure.fileSystem('git', 'unknown commit in $args'));
    });
  }

  setUp(() {
    git = MockGitRepositoryInterface();
    diff = StepLibDiff(git: git, tag: '01');
  });

  group('StepLibDiff', () {
    test('returns the lib hunks of the step own commits only', () async {
      commits(<String, (TrailerCommit, String)>{
        'aaa111': (_commit('aaa111', chain: '01', step: '01-01'), _kLibDiff),
        'bbb222': (
          _commit('bbb222', chain: '01', step: '01-02'),
          _diff('packages/demo/lib/other.dart', '  int x = 1;', '  int x = 2;'),
        ),
        'ccc333': (
          _commit('ccc333', chain: '02', step: '01-01'),
          _diff('packages/demo/lib/later.dart', '  int y = 1;', '  int y = 2;'),
        ),
      });

      final List<MutationHunk> hunks = await diff.hunks('01-01');

      expect(hunks.map((MutationHunk h) => h.file), <String>[_kLib]);
      expect(hunks.single.added, <String>[
        '  final DateTime at = clock.now();',
      ]);
      expect(hunks.single.removed, <String>[
        '  final DateTime at = DateTime.now();',
      ]);
    });

    test('excludes generated, test and pure-data hunks', () async {
      commits(<String, (TrailerCommit, String)>{
        'aaa111': (
          _commit('aaa111', chain: '01', step: '01-01'),
          '$_kLibDiff$_kGenDiff$_kTestDiff$_kConstDiff',
        ),
      });

      final List<MutationHunk> hunks = await diff.hunks('01-01');

      expect(hunks.map((MutationHunk h) => h.file), <String>[_kLib]);
    });

    test('a step with no commits has no hunks', () async {
      commits(<String, (TrailerCommit, String)>{
        'zzz999': (_commit('zzz999', chain: '01', step: '01-09'), _kLibDiff),
      });

      expect(await diff.hunks('01-01'), isEmpty);
    });
  });

  group('GateMutationSurvivors', () {
    late RunUnit u;

    setUp(() => u = RunUnit());

    Step stamped([List<String> files = const <String>[_kTestFile]]) =>
        Step.parse(
          u.step('01-01').path,
          '---\nid: 01-01\npackages: [packages/demo, packages/other]\n'
          'tests:\n'
          '${files.map((String f) => '  - file: $f\n    cases: [a]\n').join()}'
          '---\n# 01-01\n',
        );

    GateMutationSurvivors scan(bool Function(String) green) =>
        GateMutationSurvivors(
          diff: diff,
          gate: MutationGate(reverter: _Reverter(), runner: _Runner(green)),
        );

    void twoLibHunks() => commits(<String, (TrailerCommit, String)>{
      'aaa111': (
        _commit('aaa111', chain: '01', step: '01-01'),
        '$_kLibDiff$_kGuardDiff',
      ),
    });

    test(
      'counts every hunk tried and only the green ones as survivors',
      () async {
        twoLibHunks();

        final MutationScan r = await scan(
          (String path) => path == '/scratch/$_kLib',
        ).survivors(stamped(), cap: 100);

        expect(r.tried, 2);
        expect(r.survivors.map((MutationHunk h) => h.file), <String>[_kLib]);
        expect(r.seconds, greaterThanOrEqualTo(0));
      },
    );

    test('every hunk killed means tried but no survivors', () async {
      twoLibHunks();

      final MutationScan r = await scan((_) => false)
          .survivors(stamped(), cap: 100);

      expect(r.tried, 2);
      expect(r.survivors, isEmpty);
    });

    test('hunks past the cap are not tried and count as dropped', () async {
      twoLibHunks();

      final MutationScan r = await scan((_) => true)
          .survivors(stamped(), cap: 1);

      expect(r.tried, 1);
      expect(r.dropped, 1);
      expect(r.survivors.map((MutationHunk h) => h.file), <String>[_kLib]);
    });

    test('the gate runs only the step tests of the hunk package, '
        'relative to that package', () async {
      commits(<String, (TrailerCommit, String)>{
        'aaa111': (_commit('aaa111', chain: '01', step: '01-01'), _kLibDiff),
      });
      final _Runner runner = _Runner((_) => false);
      final Step step = stamped(<String>[
        _kTestFile,
        'packages/other/test/x_test.dart',
      ]);

      await GateMutationSurvivors(
        diff: diff,
        gate: MutationGate(reverter: _Reverter(), runner: runner),
      ).survivors(step, cap: 100);

      expect(runner.files, <List<String>>[
        <String>['test/stamp_test.dart'],
      ]);
    });

    test('a step with no lib hunks scans nothing', () async {
      commits(<String, (TrailerCommit, String)>{
        'aaa111': (
          _commit('aaa111', chain: '01', step: '01-01'),
          '$_kGenDiff$_kTestDiff',
        ),
      });

      final MutationScan r = await scan((_) => true)
          .survivors(stamped(), cap: 100);

      expect(r.tried, 0);
      expect(r.survivors, isEmpty);
    });
  });

  group('verdict cache key', () {
    late Directory root;
    late ScratchHunkReverter reverter;

    setUp(() {
      root = Directory.systemTemp.createTempSync('mut_key_');
      addTearDown(() => root.deleteSync(recursive: true));
      reverter = ScratchHunkReverter(
        root: root.path,
        package: 'packages/demo',
        copier: CpTreeCopier(const IoShell(), const IoFileStore()),
        files: const IoFileStore(),
      );
    });

    void write(String rel, String text) => File(p.join(root.path, rel))
      ..createSync(recursive: true)
      ..writeAsStringSync(text);

    test(
      'the same reverted lib with different step tests hashes apart',
      () async {
        const MutationHunk hunk = MutationHunk(
          file: _kLib,
          header: '@@ -1,1 +1,1 @@',
          removed: <String>['  final DateTime at = DateTime.now();'],
          added: <String>['  final DateTime at = clock.now();'],
        );
        write(_kLib, '  final DateTime at = clock.now();\n');
        write(_kTestFile, 'void main() { /* step one */ }\n');
        final ScratchTree one = await reverter.revert(hunk);
        addTearDown(one.dispose);
        write(_kTestFile, 'void main() { /* step two */ }\n');
        final ScratchTree two = await reverter.revert(hunk);
        addTearDown(two.dispose);

        expect(one.hash, isNot(two.hash));
      },
    );
  });
}
