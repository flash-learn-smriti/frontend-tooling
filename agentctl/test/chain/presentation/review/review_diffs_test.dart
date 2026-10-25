import 'package:agentctl/src/chain/presentation/review/review_diffs.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _fileA = 'packages/demo/lib/a.dart';
const _fileB = 'packages/demo/lib/b.dart';
const _generated = ':(exclude,glob)**/*.g.dart';

class _Setup {
  _Setup(this.answer) {
    when(() => git.out(any())).thenAnswer((i) async {
      final args = (i.positionalArguments.first as List).cast<String>();
      calls.add(args);
      return right(answer(args));
    });
    diffs = ReviewDiffs(
      ctx: unit.ctx,
      store: unit.store,
      git: git,
      committer: MockCommitter(),
    );
  }

  final String Function(List<String> args) answer;
  final unit = RunUnit();
  final git = MockGitRepositoryInterface();
  final calls = <List<String>>[];
  late final ReviewDiffs diffs;
}

void main() {
  setUpAll(() => registerFallbackValue(<String>[]));

  test('qualityBatches asks git for the changed names since the base '
      'excluding generated files and lockfiles, and two files with '
      '30000-character diffs make two batches (A15)', () async {
    final s = _Setup((args) {
      if (args.contains('--name-only')) return '$_fileA\n$_fileB\n';
      return '+x\n' * 10000;
    });

    final batches = await s.diffs.qualityBatches('base1');

    expect(batches, [
      [_fileA],
      [_fileB],
    ]);
    final names = s.calls.firstWhere((a) => a.contains('--name-only'));
    expect(names.take(7), [
      'diff',
      '--name-only',
      'base1',
      'HEAD',
      '--',
      '.',
      _generated,
    ]);
    expect(
      names,
      containsAll([
        ':(exclude,glob)**/*.freezed.dart',
        ':(exclude,glob)**/pubspec.lock',
        ':(exclude,glob)pubspec.lock',
        ':(exclude,glob)**/lib/l10n/**',
      ]),
    );
  });

  test('diffOf fences the diff of the files since the base and cuts one '
      'over the cap with a pointer to the rest (A15)', () async {
    final small = _Setup((_) => '+small\n');
    expect(
      await small.diffs.diffOf('base1', [_fileA, _fileB]),
      '```diff\n+small\n```',
    );
    expect(small.calls.single, ['diff', 'base1', 'HEAD', '--', _fileA, _fileB]);

    final big = _Setup((_) => 'y' * 80001);
    expect(
      await big.diffs.diffOf('base1', [_fileA]),
      '```diff\n${'y' * 80000}\n… (cut; `git diff base1 HEAD -- <file>` '
      'has the rest)\n```',
    );
  });

  test('inlineDiff fences a diff up to the inline cap, and a larger one '
      "becomes 'Too large to inline' with its fenced --stat (A15)", () async {
    final fits = _Setup((_) => 'z' * 60000);
    expect(
      await fits.diffs.inlineDiff('from1', 'to1'),
      '```diff\n${'z' * 60000}\n```',
    );
    expect(fits.calls.single.take(4), ['diff', 'from1', 'to1', '--']);
    expect(fits.calls.single, contains(_generated));

    final large = _Setup(
      (args) => args.contains('--stat') ? 'a.dart | 9 +' : 'z' * 60001,
    );
    expect(
      await large.diffs.inlineDiff('from1', 'to1'),
      'Too large to inline (60001 characters); read it with '
      '`git diff from1 to1`, file by file.\n\n```\na.dart | 9 +\n```',
    );
    final stat = large.calls.firstWhere((a) => a.contains('--stat'));
    expect(stat.take(5), ['diff', '--stat', 'from1', 'to1', '--']);
  });

  test("unitDiff of a spec step is the inline diff from its first commit's "
      "parent to its last commit, and '' for a step with no commits "
      '(A15)', () async {
    final s = _Setup((_) => '+spec\n');
    s.unit
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('bbbbbbbb2', '01-02', 'red')
      ..commit('cccccccc3', '01-01', 'green');

    final diff = await s.diffs.unitDiff('spec', '01-01', 'base1');

    expect(diff, '```diff\n+spec\n```');
    expect(s.calls.single.take(4), ['diff', 'aaaaaaaa1^', 'cccccccc3', '--']);
    expect(await s.diffs.unitDiff('spec', '01-09', 'base1'), '');
  });

  test('unitDiff of a quality batch B2 is diffOf the second batch, and B0, '
      "B9 and Bx give '' (A15)", () async {
    var diffsOfB = 0;
    final s = _Setup((args) {
      if (args.contains('--name-only')) return '$_fileA\n$_fileB\n';
      if (args.last == _fileB && ++diffsOfB == 2) return '+second\n';
      return '+x\n' * 10000;
    });

    expect(
      await s.diffs.unitDiff('quality', 'B2', 'base1'),
      '```diff\n+second\n```',
    );
    expect(s.calls.last, ['diff', 'base1', 'HEAD', '--', _fileB]);
    expect(await s.diffs.unitDiff('quality', 'B0', 'base1'), '');
    expect(await s.diffs.unitDiff('quality', 'B9', 'base1'), '');
    expect(await s.diffs.unitDiff('quality', 'Bx', 'base1'), '');
  });
}
