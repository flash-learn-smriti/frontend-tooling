import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/gates/clone_stage.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kHelper = '''
int total(List<int> values) {
  int sum = 0;
  for (final int value in values) {
    if (value > 0) {
      sum += value;
    }
  }
  final int doubled = sum * 2;
  return doubled;
}
''';

const String _kOther = r'''
String label(Map<String, int> counts) {
  final StringBuffer out = StringBuffer();
  for (final MapEntry<String, int> e in counts.entries) {
    if (e.value > 0) {
      out.write('${e.key}=${e.value};');
    } else {
      out.write('${e.key}=none;');
    }
  }
  return out.toString();
}
''';

const String _kOriginal = 'packages/demo/test/a_test.dart';
const String _kCopy = 'packages/demo/test/b_test.dart';

void main() {
  late Fixture f;
  late String base;
  late MockCommitter committer;
  late MockFindingFixer fixer;

  setUpAll(() {
    registerFallbackValue(<Finding>[]);
    registerFallbackValue(ReviewBook(const ReviewState(findings: <Finding>[])));
    registerFallbackValue((ReviewState s) {});
  });

  Future<void> commitFile(String path, String content) async {
    f.write(path, content);
    await f.git(<String>['add', path]);
    await f.git(<String>['commit', '-q', '-m', path]);
  }

  setUp(() async {
    f = await Fixture.create();
    await commitFile(_kOriginal, _kHelper);
    base = await f.git(<String>['rev-parse', 'HEAD']);
    committer = MockCommitter();
    fixer = MockFindingFixer();
    when(() => committer.chainBase()).thenAnswer((_) async => base);
    when(() => fixer.fixBatch(any(), any(), any(), any()))
        .thenAnswer((_) async {});
  });

  tearDown(() => f.dispose());

  CloneStage stage(RunUnit u, {GitRepositoryInterface? git}) => CloneStage(
    ctx: u.ctx,
    store: u.store,
    ws: f.ws,
    paths: StatePaths('${f.dir.path}/.state', files: f.ws.files),
    git: git ?? gitFor(f.ws),
    committer: committer,
    fixer: fixer,
    records: RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: f.ws,
      paths: StatePaths('${f.dir.path}/.state', files: f.ws.files),
      clock: u.clock,
    ),
  );

  void verifyNothingFixed() =>
      verifyNever(() => fixer.fixBatch(any(), any(), any(), any()));

  List<List<Finding>> fixedBatches() => <List<Finding>>[
    for (final dynamic b in verify(
      () => fixer.fixBatch('clone', captureAny(), any(), any()),
    ).captured)
      b as List<Finding>,
  ];

  test('a copied block is fixed once as a clone convention finding', () async {
    await commitFile(_kCopy, _kHelper);

    await stage(RunUnit()).run();

    final Finding finding = fixedBatches().single.single;
    expect(finding.category, 'convention');
    expect(finding.file, _kCopy);
    expect(finding.line, 1);
    expect(finding.data['body'], contains(_kOriginal));
  });

  test('a chain that adds no copy fixes nothing', () async {
    await commitFile(_kCopy, 'void main() {}\n');

    await stage(RunUnit()).run();

    verifyNothingFixed();
  });

  test('a copy in a package outside clonePackages is not fixed', () async {
    await commitFile(_kCopy, _kHelper);

    await stage(
      RunUnit(budgets: const Budgets(clonePackages: <String>['apps'])),
    ).run();

    verifyNothingFixed();
  });

  test('a copy shorter than cloneMinLines is not fixed', () async {
    await commitFile(_kCopy, _kHelper);

    await stage(RunUnit(budgets: const Budgets(cloneMinLines: 20))).run();

    verifyNothingFixed();
  });

  for (final String phase in <String>['review-fix', 'review-defer']) {
    test('a finding settled by $phase is not fixed again', () async {
      await commitFile(_kCopy, _kHelper);
      final RunUnit u = RunUnit();
      await stage(u).run();
      final Finding finding = fixedBatches().single.single;
      clearInteractions(fixer);
      u.commit('sha1', '', phase, review: 'clone', finding: finding.id);

      await stage(u).run();

      verifyNothingFixed();
    });
  }

  test('a re-run keeps the findings deferred by an earlier run', () async {
    await commitFile(_kCopy, _kHelper);
    final RunUnit u = RunUnit();
    final List<String> deferred = <String>[];
    when(() => fixer.fixBatch(any(), any(), any(), any())).thenAnswer((
      Invocation i,
    ) async {
      final ReviewBook book = i.positionalArguments[2] as ReviewBook;
      for (final Finding finding in i.positionalArguments[1] as List<Finding>) {
        book.put(finding.copyWith(deferred: true));
        deferred.add(finding.id);
      }
      (i.positionalArguments[3] as void Function(ReviewState))(book.state);
    });
    await stage(u).run();
    u.commit('sha1', '', 'review-defer', review: 'clone', finding: deferred[0]);
    await commitFile('packages/demo/test/c_test.dart', _kHelper);

    await stage(u).run();

    final ReviewState saved = stage(u).records.reviewState('clone')!;
    expect(deferred, hasLength(2));
    expect(<String>[for (final Finding x in saved.deferred) x.id], deferred);
  });

  test('findings sharing a file pair go to the fixer in one batch', () async {
    await commitFile(_kOriginal, '$_kHelper\nint one = 1;\n$_kOther');
    base = await f.git(<String>['rev-parse', 'HEAD']);
    await commitFile(_kCopy, '$_kHelper\nint two = 2;\n$_kOther');

    await stage(RunUnit()).run();

    final List<List<Finding>> batches = fixedBatches();
    expect(batches, hasLength(1));
    expect(batches.single, hasLength(2));
    expect(
      <String>{for (final Finding x in batches.single) x.file},
      <String>{_kCopy},
    );
  });

  test('findings of different file pairs go in separate batches', () async {
    await commitFile(_kCopy, _kHelper);
    await commitFile('packages/demo/test/c_test.dart', _kHelper);

    await stage(RunUnit()).run();

    final List<List<Finding>> batches = fixedBatches();
    expect(batches, hasLength(2));
    expect(<int>[for (final List<Finding> b in batches) b.length], <int>[1, 1]);
  });

  test('a finding settled earlier is left out of the batch', () async {
    await commitFile(_kOriginal, '$_kHelper\nint one = 1;\n$_kOther');
    base = await f.git(<String>['rev-parse', 'HEAD']);
    await commitFile(_kCopy, '$_kHelper\nint two = 2;\n$_kOther');
    final RunUnit u = RunUnit();
    await stage(u).run();
    final List<Finding> first = fixedBatches().single;
    clearInteractions(fixer);
    u.commit('sha1', '', 'review-fix', review: 'clone', finding: first[0].id);

    await stage(u).run();

    final List<List<Finding>> batches = fixedBatches();
    expect(batches, hasLength(1));
    expect(
      <String>[for (final Finding x in batches.single) x.id],
      <String>[first[1].id],
    );
  });

  test('a failing diff ends the stage without throwing', () async {
    await commitFile(_kCopy, _kHelper);
    final MockGitRepositoryInterface git = MockGitRepositoryInterface();
    when(() => git.out(any())).thenAnswer(
      (_) async =>
          const Left<Failure, String>(Failure.process('git diff', 1, 'boom')),
    );

    await expectLater(stage(RunUnit(), git: git).run(), completes);

    verifyNothingFixed();
  });
}
