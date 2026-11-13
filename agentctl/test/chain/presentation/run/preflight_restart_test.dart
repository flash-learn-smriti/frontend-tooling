import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/preflight_unit.dart';

bool _any(String _) => true;

void main() {
  setUpAll(() {
    registerFallbackValue(const CommitScope(allowed: _any));
  });

  void mergeBase(PreflightUnit p, String answer) {
    when(() => p.git.out(any(that: contains('merge-base'))))
        .thenAnswer((_) async => right(answer));
  }

  test("without self hosting, a different tool/agentctl tree after branch setup logs that agentctl changed and returns false before resolving or opening a PR (A17)", () async {
    final p = PreflightUnit()..happy();
    final trees = ['before', 'after'];
    when(() => p.git.out(any(that: contains('ls-tree'))))
        .thenAnswer((_) async => right(trees.removeAt(0)));

    final proceed = await p.preflight.preflight();

    expect(proceed, isFalse);
    expect(
      p.u.log,
      contains('  agentctl changed on origin/feat-topic; restarting it'),
    );
    verifyNever(() => p.dependencies.resolve(any()));
    expect(p.github.calls, isNot(contains('createPr')));
  });

  test("under self hosting, a merge-base with origin/dev other than the trusted root's ref logs that it moved and returns false (A17)", () async {
    final p = PreflightUnit(
      selfHosting: true,
      root: TrustedRoot('/r', 'r1', files: const IoFileStore()),
    )..happy();
    mergeBase(p, 'r2');

    final proceed = await p.preflight.preflight();

    expect(proceed, isFalse);
    expect(
      p.u.log,
      contains(
        '  the merge-base with origin/dev moved from r1 to r2; '
        'restarting on a new trusted root',
      ),
    );
  });

  test("under self hosting, a merge-base equal to the trusted root's ref returns true and never compares the tree (A17)", () async {
    final p = PreflightUnit(
      selfHosting: true,
      root: TrustedRoot('/r', 'r1', files: const IoFileStore()),
    )..happy();
    mergeBase(p, 'r1');

    final proceed = await p.preflight.preflight();

    expect(proceed, isTrue);
    verifyNever(() => p.git.out(any(that: contains('ls-tree'))));
  });

  test("a Halt from resolving dependencies becomes a GateError of its reason and details (A17)", () async {
    final p = PreflightUnit()..happy();
    when(() => p.dependencies.resolve(any()))
        .thenThrow(Halt('deps', 'the SDK changed', details: 'run setup'));

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          'the SDK changed:\nrun setup',
        ),
      ),
    );
  });

  test("with no commits since the base, preflight commits 'chore(topic): start chain 01' with start trailers and a scope that allows nothing, then pushes the branch once without force (A17)", () async {
    final p = PreflightUnit()..happy();
    when(() => p.committer.refreshCommits()).thenAnswer((_) async {});
    when(
      () => p.repo.commit(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => 'abcdef01');

    await p.preflight.preflight();

    final scope =
        verify(
              () => p.repo.commit(
                subject: 'chore(topic): start chain 01',
                trailers: {
                  'Topic': 'topic',
                  'Chain': '01',
                  'Step': '',
                  'Phase': 'start',
                  'Review': '',
                  'Finding': '',
                },
                scope: captureAny(named: 'scope'),
                body: any(named: 'body'),
              ),
            ).captured.single
            as CommitScope;
    expect(scope.allowed('x'), isFalse);
    verify(() => p.repo.push('feat-topic--01')).called(1);
    verifyNever(() => p.repo.push(any(), force: true));
  });

  test("opening the PR runs outside the display budget and the label edit inside it (A17)", () async {
    final p = PreflightUnit()..happy();

    await p.preflight.preflight();

    expect(p.github.calls, contains('createPr'));
    expect(p.github.displayed, isNot(contains('createPr')));
    expect(p.github.displayed, contains('editPr'));
  });
}
