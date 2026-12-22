import 'dart:io';

import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/chain/presentation/phases/red_probe.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/cp_tree_copier.dart';
import 'package:agentctl/src/workspace/domain/tree_copier.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/ladder_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

Set<String> _listTree(String root) => <String>{
  for (final FileSystemEntity e in Directory(
    root,
  ).listSync(recursive: true, followLinks: false))
    if (e is File) p.posix.joinAll(p.split(p.relative(e.path, from: root))),
};

void main() {
  late Fixture f;
  late RunUnit u;
  late Step step;
  late MockAgentRunner runner;
  late List<String> worktrees;
  late Set<String> seenInScratch;
  late bool existedDuringRun;
  late void Function(String scratch) onRun;

  setUpAll(() {
    registerFallbackValue(ladderSpec('fallback', 'p'));
  });

  setUp(() async {
    f = await Fixture.create();
    await (f
          ..write('.gitignore', '.dart_tool/\nbuild/\n')
          ..write('packages/demo/lib/gone.dart', 'int gone() => 1;\n'))
        .git(<String>['add', '.gitignore', 'packages/demo/lib/gone.dart']);
    await f.git(<String>['commit', '-q', '-m', 'ignore and gone']);

    f
      ..delete('packages/demo/lib/gone.dart')
      ..write('packages/demo/test/answer_01_01_test.dart', 'void main() {}\n')
      ..write('build/out.dill', 'dill\n')
      ..write('packages/demo/build/unit_test_assets/a.dill', 'dill\n')
      ..write('packages/demo/.dart_tool/flutter_build/cache.txt', 'cache\n')
      ..write(
        '.dart_tool/package_config.json',
        '{"configVersion": 2, "packages": []}\n',
      )
      ..write('.dart_tool/native_assets.yaml', 'native-assets: {}\n')
      ..write('pubspec.yaml', 'name: root\n')
      ..write('packages/demo/pubspec.yaml', 'name: demo\n')
      ..write('packages/demo/.dart_tool/pub/workspace_ref.json', '{}\n');

    final Plan plan = Plan.load(f.ws, 'topic');
    step = plan.step('01-01');
    u = RunUnit(plan: plan);

    worktrees = <String>[];
    seenInScratch = <String>{};
    existedDuringRun = false;
    onRun = (String scratch) => throw StateError('agent boom');
    runner = MockAgentRunner();
    when(() => runner.run(any())).thenAnswer((_) async {
      final String scratch = worktrees.last;
      existedDuringRun = Directory(scratch).existsSync();
      seenInScratch = _listTree(scratch);
      onRun(scratch);
      throw StateError('agent boom');
    });
  });

  tearDown(() => f.dispose());

  AgentRunner runnerFor({
    required String worktree,
    required Map<String, String> baseEnv,
    required String Function(String) transcriptPath,
    void Function(String)? log,
  }) {
    worktrees.add(worktree);
    return runner;
  }

  RedProbe probeWith({bool withGit = true, TreeCopier? copier}) => RedProbe(
    ctx: u.ctx,
    store: u.store,
    ws: f.ws,
    runnerFor: runnerFor,
    ledger: u.ledger,
    git: withGit ? gitFor(f.ws) : null,
    copier: copier ?? CpTreeCopier(f.ws.shell, f.ws.files),
  );

  Future<Set<String>> scratchSetFor(TreeCopier copier) async {
    worktrees.clear();
    await expectLater(
      probeWith(copier: copier).run(step),
      throwsA(isA<StateError>()),
    );
    return seenInScratch;
  }

  MockTreeCopier bulkCopier({required bool gnu, Either<Failure, Unit>? copy}) {
    final MockTreeCopier copier = MockTreeCopier();
    when(copier.available).thenAnswer((_) async => gnu);
    when(() => copier.copy(any(), any(), any()))
        .thenAnswer((Invocation inv) async {
          if (copy != null) {
            return copy;
          }
          final String to = inv.positionalArguments[2] as String;
          File(p.join(to, step.path))
            ..createSync(recursive: true)
            ..writeAsStringSync(f.ws.read(step.path));
          return right(unit);
        });
    return copier;
  }

  test('copies tracked and untracked-not-ignored files into the scratch copy '
      '(#904)', () async {
    await expectLater(probeWith().run(step), throwsA(isA<StateError>()));

    expect(seenInScratch, contains('packages/demo/lib/demo.dart'));
    expect(
      seenInScratch,
      contains('packages/demo/test/answer_01_01_test.dart'),
    );
    expect(
      seenInScratch,
      contains('docs/specs/topic/chains/01-first/01-01-a.md'),
    );
  });

  test('leaves ignored build output out of the scratch copy (#904)', () async {
    await expectLater(probeWith().run(step), throwsA(isA<StateError>()));

    expect(seenInScratch, isNot(contains('build/out.dill')));
    expect(
      seenInScratch,
      isNot(contains('packages/demo/build/unit_test_assets/a.dill')),
    );
    expect(
      seenInScratch,
      isNot(contains('packages/demo/.dart_tool/flutter_build/cache.txt')),
    );
  });

  test('copies the root package_config.json and native_assets.yaml even '
      'though they are ignored (#904)', () async {
    await expectLater(probeWith().run(step), throwsA(isA<StateError>()));

    expect(seenInScratch, contains('.dart_tool/package_config.json'));
    expect(seenInScratch, contains('.dart_tool/native_assets.yaml'));
  });

  test(
    'copies each package workspace_ref.json though it is ignored (#904)',
    () async {
      await expectLater(probeWith().run(step), throwsA(isA<StateError>()));

      expect(
        seenInScratch,
        contains('packages/demo/.dart_tool/pub/workspace_ref.json'),
      );
    },
  );

  test('skips a tracked file deleted from disk without failing the probe '
      '(#904)', () async {
    await expectLater(probeWith().run(step), throwsA(isA<StateError>()));

    expect(seenInScratch, isNot(contains('packages/demo/lib/gone.dart')));
  });

  test('never copies .git into the scratch copy (#904)', () async {
    await expectLater(probeWith().run(step), throwsA(isA<StateError>()));

    expect(seenInScratch.where((String e) => e.startsWith('.git/')), isEmpty);
    expect(Directory(p.join(worktrees.single, '.git')).existsSync(), isFalse);
  });

  test('the scratch copy exists during the prober run and is deleted after '
      'it throws (#904)', () async {
    await expectLater(probeWith().run(step), throwsA(isA<StateError>()));

    expect(worktrees, hasLength(1));
    expect(worktrees.single, isNot(f.ws.root));
    expect(existedDuringRun, isTrue);
    expect(Directory(worktrees.single).existsSync(), isFalse);
  });

  test('a prober write into the scratch copy never reaches the real '
      'worktree (#904)', () async {
    final String before = await f.git(<String>['status', '--porcelain']);
    onRun = (String scratch) {
      File(p.join(scratch, 'packages/demo/lib/demo.dart'))
          .writeAsStringSync('int answer() => 42;\n');
      File(p.join(scratch, 'packages/demo/lib/probe_only.dart'))
          .writeAsStringSync('int probe() => 1;\n');
    };

    await expectLater(probeWith().run(step), throwsA(isA<StateError>()));

    expect(f.ws.read('packages/demo/lib/demo.dart'), 'int answer() => 0;\n');
    expect(f.ws.exists('packages/demo/lib/probe_only.dart'), isFalse);
    expect(await f.git(<String>['status', '--porcelain']), before);
  });

  test('throws a clear error before launching the prober when git is '
      'null (#904)', () async {
    await expectLater(
      probeWith(withGit: false).run(step),
      throwsA(
        isA<StateError>().having(
          (StateError e) => e.message,
          'message',
          contains('git'),
        ),
      ),
    );

    verifyNever(() => runner.run(any()));
    expect(worktrees, isEmpty);
  });

  test('hands the bulk copier only the regular files that exist, relative '
      'to the root (#904)', () async {
    final MockTreeCopier copier = bulkCopier(gnu: true);

    await expectLater(
      probeWith(copier: copier).run(step),
      throwsA(isA<StateError>()),
    );

    final List<String> rels =
        verify(() => copier.copy(any(), captureAny(), any())).captured.single
            as List<String>;
    for (final String want in <String>[
      'packages/demo/lib/demo.dart',
      'packages/demo/test/answer_01_01_test.dart',
      'docs/specs/topic/chains/01-first/01-01-a.md',
      '.dart_tool/package_config.json',
      '.dart_tool/native_assets.yaml',
    ]) {
      expect(rels, contains(want));
    }
    expect(rels, isNot(contains('build/out.dill')));
    expect(rels, isNot(contains('packages/demo/lib/gone.dart')));
    expect(rels.where((String r) => r.startsWith('.git/')), isEmpty);
  });

  test(
    'a successful bulk copy is not followed by a per-file copy (#904)',
    () async {
      final MockTreeCopier copier = bulkCopier(gnu: true);

      final Set<String> scratch = await scratchSetFor(copier);

      verify(() => copier.copy(any(), any(), any())).called(1);
      expect(scratch, isNot(contains('packages/demo/lib/demo.dart')));
    },
  );

  test(
    'a Left from the bulk copy falls back to the same per-file set (#904)',
    () async {
      final Set<String> bulk = await scratchSetFor(
        CpTreeCopier(f.ws.shell, f.ws.files),
      );
      final MockTreeCopier failing = bulkCopier(
        gnu: true,
        copy: left(const Failure.process('cp', 1, 'cp: boom')),
      );

      final Set<String> fallback = await scratchSetFor(failing);

      expect(bulk, contains('packages/demo/lib/demo.dart'));
      verify(() => failing.copy(any(), any(), any())).called(1);
      expect(fallback, bulk);
    },
  );

  test('falls back to the per-file copy without trying the bulk copy when cp '
      'is not GNU (#904)', () async {
    final Set<String> bulk = await scratchSetFor(
      CpTreeCopier(f.ws.shell, f.ws.files),
    );
    final MockTreeCopier nonGnu = bulkCopier(gnu: false);

    final Set<String> fallback = await scratchSetFor(nonGnu);

    verify(nonGnu.available).called(1);
    verifyNever(() => nonGnu.copy(any(), any(), any()));
    expect(fallback, bulk);
  });

  test(
    'a partial bulk copy is overwritten by the per-file fallback (#904)',
    () async {
      final MockTreeCopier partial = MockTreeCopier();
      when(partial.available).thenAnswer((_) async => true);
      when(() => partial.copy(any(), any(), any()))
          .thenAnswer((Invocation inv) async {
            final String to = inv.positionalArguments[2] as String;
            File(p.join(to, 'packages/demo/lib/demo.dart'))
              ..createSync(recursive: true)
              ..writeAsStringSync('stale\n');
            return left(const Failure.process('cp', 1, 'cp: boom'));
          });
      String? copiedDemo;
      onRun = (String scratch) {
        copiedDemo = File(p.join(scratch, 'packages/demo/lib/demo.dart'))
            .readAsStringSync();
      };

      await expectLater(
        probeWith(copier: partial).run(step),
        throwsA(isA<StateError>()),
      );

      verify(() => partial.copy(any(), any(), any())).called(1);
      expect(copiedDemo, 'int answer() => 0;\n');
    },
  );
}
