import 'dart:math';

import 'package:agentctl/src/chain/domain/review_batches.dart';
import 'package:agentctl/src/chain/presentation/review/review_diffs.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kFileA = 'packages/demo/lib/a.dart';
const String _kFileB = 'packages/demo/lib/b.dart';
const String _kFileC = 'packages/demo/lib/c.dart';
const String _kOther = 'packages/aaa/lib/x.dart';
const String _kGenerated = ':(exclude,glob)**/*.g.dart';

class _Setup {
  _Setup(this.answer) {
    when(() => git.out(any())).thenAnswer((Invocation i) async {
      final List<String> args = (i.positionalArguments.first as List<dynamic>)
          .cast<String>();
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
  final RunUnit unit = RunUnit();
  final MockGitRepositoryInterface git = MockGitRepositoryInterface();
  final List<List<String>> calls = <List<String>>[];
  late final ReviewDiffs diffs;
}

void main() {
  setUpAll(() => registerFallbackValue(<String>[]));

  test('qualityBatches lists changed names since the base and splits two big '
      'files into two batches (A15)', () async {
    final _Setup s = _Setup((List<String> args) {
      if (args.contains('--name-only')) {
        return '$_kFileA\n$_kFileB\n';
      }
      return '+x\n' * 10000;
    });

    final List<List<String>> batches = await s.diffs.qualityBatches('base1');

    expect(batches, <List<String>>[
      <String>[_kFileA],
      <String>[_kFileB],
    ]);
    final List<String> names = s.calls.firstWhere(
      (List<String> a) => a.contains('--name-only'),
    );
    expect(names.take(7), <String>[
      'diff',
      '--name-only',
      'base1',
      'HEAD',
      '--',
      '.',
      _kGenerated,
    ]);
    expect(names.skip(7), <String>[
      ':(exclude,glob)**/*.freezed.dart',
      ':(exclude,glob)**/*.config.dart',
      ':(exclude,glob)**/*.module.dart',
      ':(exclude,glob)**/*.mocks.dart',
      ':(exclude,glob)**/*.gr.dart',
      ':(exclude,glob)**/*.pb*.dart',
      ':(exclude,glob)**/lib/l10n/**',
      ':(exclude,glob)**/pubspec.lock',
      ':(exclude,glob)pubspec.lock',
    ]);
  });

  test('diffOf fences the diff since the base and cuts an over-cap diff with a '
      'pointer (A15)', () async {
    final _Setup small = _Setup((_) => '+small\n');
    expect(
      await small.diffs.diffOf('base1', <String>[_kFileA, _kFileB]),
      '```diff\n+small\n```',
    );
    expect(small.calls.single, <String>[
      'diff',
      'base1',
      'HEAD',
      '--',
      _kFileA,
      _kFileB,
    ]);

    final _Setup big = _Setup((_) => 'y' * 80001);
    expect(
      await big.diffs.diffOf('base1', <String>[_kFileA]),
      '```diff\n${'y' * 80000}\n… (cut; `git diff base1 HEAD -- <file>` '
      'has the rest)\n```',
    );
  });

  test('inlineDiff fences a diff under the cap, and a larger one becomes '
      "'Too large to inline' (A15)", () async {
    final _Setup fits = _Setup((_) => 'z' * 60000);
    expect(
      await fits.diffs.inlineDiff('from1', 'to1'),
      '```diff\n${'z' * 60000}\n```',
    );
    expect(fits.calls.single.take(4), <String>['diff', 'from1', 'to1', '--']);
    expect(fits.calls.single, contains(_kGenerated));

    final _Setup large = _Setup(
      (List<String> args) =>
          args.contains('--stat') ? 'a.dart | 9 +' : 'z' * 60001,
    );
    expect(
      await large.diffs.inlineDiff('from1', 'to1'),
      'Too large to inline (60001 characters); read it with '
      '`git diff from1 to1`, file by file.\n\n```\na.dart | 9 +\n```',
    );
    final List<String> stat = large.calls.firstWhere(
      (List<String> a) => a.contains('--stat'),
    );
    expect(stat.take(5), <String>['diff', '--stat', 'from1', 'to1', '--']);
  });

  test("unitDiff of a spec step is its commits' inline diff, and '' for a step "
      'with no commits (A15)', () async {
    final _Setup s = _Setup((_) => '+spec\n');
    s.unit
      ..commit('aaaaaaaa1', '01-01', 'red')
      ..commit('bbbbbbbb2', '01-02', 'red')
      ..commit('cccccccc3', '01-01', 'green');

    final String diff = await s.diffs.unitDiff('spec', '01-01', 'base1');

    expect(diff, '```diff\n+spec\n```');
    expect(s.calls.single.take(4), <String>[
      'diff',
      'aaaaaaaa1^',
      'cccccccc3',
      '--',
    ]);
    expect(await s.diffs.unitDiff('spec', '01-09', 'base1'), '');
  });

  test('unitDiff of a quality batch B2 is diffOf the second batch, and B0, '
      "B9 and Bx give '' (A15)", () async {
    int diffsOfB = 0;
    final _Setup s = _Setup((List<String> args) {
      if (args.contains('--name-only')) {
        return '$_kFileA\n$_kFileB\n';
      }
      if (args.last == _kFileB && ++diffsOfB == 2) {
        return '+second\n';
      }
      return '+x\n' * 10000;
    });

    expect(
      await s.diffs.unitDiff('quality', 'B2', 'base1'),
      '```diff\n+second\n```',
    );
    expect(s.calls.last, <String>['diff', 'base1', 'HEAD', '--', _kFileB]);
    expect(await s.diffs.unitDiff('quality', 'B0', 'base1'), '');
    expect(await s.diffs.unitDiff('quality', 'B9', 'base1'), '');
    expect(await s.diffs.unitDiff('quality', 'Bx', 'base1'), '');
  });

  group('batch halves', () {
    _Setup batchTwo() {
      int cDiffs = 0;
      return _Setup((List<String> args) {
        if (args.contains('--name-only')) {
          return '$_kOther\n$_kFileA\n$_kFileB\n$_kFileC\n';
        }
        final List<String> files = args.sublist(args.indexOf('--') + 1);
        if (files.length == 3) {
          return '+whole\n';
        }
        if (files.length == 2) {
          return '+first\n';
        }
        if (files.single == _kOther) {
          return '+x\n' * 10000;
        }
        if (files.single == _kFileC && ++cDiffs == 3) {
          return '+last\n';
        }
        return '+x\n' * 3000;
      });
    }

    test("halves splits a batch's files in order, the first half taking the "
        'odd one (A28)', () {
      void expectHalves(List<String> files, List<String> a, List<String> b) {
        final (List<String> first, List<String> second) = halves(files);
        expect(first, a);
        expect(second, b);
      }

      expectHalves(<String>['a', 'b', 'c'], <String>['a', 'b'], <String>['c']);
      expectHalves(<String>['a', 'b', 'c', 'd'], <String>['a', 'b'], <String>[
        'c',
        'd',
      ]);
      expectHalves(<String>['a', 'b'], <String>['a'], <String>['b']);
      expectHalves(<String>['a'], <String>['a'], <String>[]);
    });

    test('unitDiff of B2a and B2b is the diff of each half of batch 2 '
        '(A28)', () async {
      final _Setup s = batchTwo();

      expect(
        await s.diffs.unitDiff('quality', 'B2a', 'base1'),
        '```diff\n+first\n```',
      );
      expect(s.calls.last, <String>[
        'diff',
        'base1',
        'HEAD',
        '--',
        _kFileA,
        _kFileB,
      ]);
      expect(
        await s.diffs.unitDiff('quality', 'B2b', 'base1'),
        '```diff\n+last\n```',
      );
      expect(s.calls.last, <String>['diff', 'base1', 'HEAD', '--', _kFileC]);
    });

    test("unitDiff of B2c or B2ab gives '' (A28)", () async {
      final _Setup s = batchTwo();

      expect(await s.diffs.unitDiff('quality', 'B2c', 'base1'), '');
      expect(await s.diffs.unitDiff('quality', 'B2ab', 'base1'), '');
    });

    test('unitDiff of B2 is still the whole batch (A28)', () async {
      final _Setup s = batchTwo();

      expect(
        await s.diffs.unitDiff('quality', 'B2', 'base1'),
        '```diff\n+whole\n```',
      );
      expect(s.calls.last, <String>[
        'diff',
        'base1',
        'HEAD',
        '--',
        _kFileA,
        _kFileB,
        _kFileC,
      ]);
    });

    test(
      'seeded random file lists: halves rejoin to the list, differ by at most '
      'one (A28)',
      () {
        final Random random = Random(28);
        const String alphabet = 'abc/._';
        for (int run = 0; run < 100; run++) {
          final List<String> files = List<String>.generate(
            random.nextInt(41),
            (_) => String.fromCharCodes(
              List<int>.generate(
                1 + random.nextInt(8),
                (_) => alphabet.codeUnitAt(random.nextInt(alphabet.length)),
              ),
            ),
          );
          final (List<String> first, List<String> second) = halves(files);

          expect(<String>[...first, ...second], files);
          expect(first.length - second.length, inInclusiveRange(0, 1));
        }
      },
    );
  });
}
