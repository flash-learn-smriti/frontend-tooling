import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/preflight_unit.dart';

Matcher gateError(Object message) =>
    isA<GateError>().having((GateError e) => e.message, 'message', message);

PullRequest openChainOnePr() => const PullRequest(
  1,
  'https://pr/feat-topic--01',
  'OPEN',
  base: 'feat-topic',
  headOid: 'oid1',
);

void main() {
  setUpAll(() => registerFallbackValue(CommitScope(allowed: (_) => false)));

  test("on chain 01's branch with uncommitted changes, chain 02 throws the "
      'foreign branch message before the dirty check (A17)', () async {
    final PreflightUnit p = PreflightUnit(chainNumber: 2, chains: 2)..happy();
    when(p.git.branch).thenAnswer((_) async => right('feat-topic--01'));
    when(p.repo.pending)
        .thenAnswer((_) async => <Change>[const Change('M', 'a.dart')]);

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        gateError(
          allOf(
            contains('on "feat-topic--01"'),
            contains('run the chain from the feature worktree'),
          ),
        ),
      ),
    );
  });

  test('uncommitted changes with a retry pending go on (A17)', () async {
    final PreflightUnit p = PreflightUnit(retry: true)..happy();
    when(p.repo.pending)
        .thenAnswer((_) async => <Change>[const Change('M', 'a.dart')]);
    p.u.store.update((RunState s) => s.copyWith(retryUnit: '01-01/red'));

    expect(await p.preflight.preflight(), isTrue);
  });

  test('uncommitted changes with a pending override go on (A17)', () async {
    final PreflightUnit p = PreflightUnit()..happy();
    when(p.repo.pending)
        .thenAnswer((_) async => <Change>[const Change('M', 'a.dart')]);
    p.u.store.update(
      (RunState s) =>
          s.copyWith(pendingOverride: GateOverride('01-01/red', 'reason')),
    );

    expect(await p.preflight.preflight(), isTrue);
  });

  test("uncommitted changes with another chain's current.json throw "
      "'no interrupted phase to resume' (A17)", () async {
    final PreflightUnit p = PreflightUnit()..happy();
    when(p.repo.pending)
        .thenAnswer((_) async => <Change>[const Change('M', 'a.dart')]);
    const InProgress(
      chain: '02',
      key: '01-01/red',
      role: 'test-writer',
      rung: 0,
      attempt: 1,
      session: 's-2',
      model: 'm',
      effort: 'e',
    ).save(p.u.paths.inProgress, files: p.u.files);

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        gateError(
          allOf(
            startsWith(
              'uncommitted changes and no interrupted phase to resume:',
            ),
            contains('  M a.dart'),
          ),
        ),
      ),
    );
  });

  test(
    'a chain branch that exists locally is switched to, not created (A17)',
    () async {
      final PreflightUnit p = PreflightUnit()..happy();
      when(() => p.git.branchExists('feat-topic--01'))
          .thenAnswer((_) async => right(true));

      expect(await p.preflight.preflight(), isTrue);
      verify(() => p.git.out(<String>['switch', 'feat-topic--01'])).called(1);
      verifyNever(() => p.git.out(any(that: contains('-c'))));
      verifyNever(() => p.git.out(any(that: contains('--track'))));
    },
  );

  test(
    'a chain branch only on origin is checked out with switch --track (A17)',
    () async {
      final PreflightUnit p = PreflightUnit()..happy();
      when(() => p.repo.remoteBranchExists('feat-topic--01'))
          .thenAnswer((_) async => true);

      expect(await p.preflight.preflight(), isTrue);
      verify(
        () => p.git.out(<String>['switch', '--track', 'origin/feat-topic--01']),
      ).called(1);
      verifyNever(() => p.git.out(<String>['switch', 'feat-topic--01']));
    },
  );

  test('a chain branch found nowhere is created with switch -c from the base ref (A17)', () async {
    final PreflightUnit p = PreflightUnit()..happy();

    expect(await p.preflight.preflight(), isTrue);
    verify(
      () => p.git.out(<String>[
        'switch',
        '-c',
        'feat-topic--01',
        'origin/feat-topic',
      ]),
    ).called(1);
  });

  test(
    'preflight pushes the chain branch before it resolves dependencies (A17)',
    () async {
      final PreflightUnit p = PreflightUnit()..happy();

      expect(await p.preflight.preflight(), isTrue);
      verifyInOrder(<dynamic Function()>[
        () => p.repo.push('feat-topic--01'),
        () => p.dependencies.resolve('preflight'),
      ]);
    },
  );

  test(
    'the chain PR is created, then labelled agent:running, in that order (A17)',
    () async {
      final PreflightUnit p = PreflightUnit()..happy();

      expect(await p.preflight.preflight(), isTrue);
      expect(p.github.events, <String>[
        'createPr feat-topic--01',
        'labels [agent:running]',
      ]);
    },
  );

  test(
    'preflight creates the state directories before it touches git (A17)',
    () async {
      final PreflightUnit p = PreflightUnit()..happy();

      expect(await p.preflight.preflight(), isTrue);
      for (final String d in <String>[
        'settings',
        'briefs',
        'logs',
        'stop',
        'review',
        'bin',
        'gate-cache',
        'tooling',
      ]) {
        expect(p.u.files.exists('${p.u.paths.dir}/$d'), isTrue, reason: d);
      }
    },
  );

  test(
    'preflight fetches origin before it pushes the chain branch (A17)',
    () async {
      final PreflightUnit p = PreflightUnit()..happy();

      expect(await p.preflight.preflight(), isTrue);
      verifyInOrder(<dynamic Function()>[
        p.repo.fetch,
        () => p.repo.push('feat-topic--01'),
      ]);
    },
  );

  test(
    'a resumed chain on a clean tree with no step commits counts as started: '
    'the base is not merged and restack is told the chain is running (A17)',
    () async {
      final PreflightUnit p = PreflightUnit(chainNumber: 2, chains: 2)..happy();
      p.github.prs['feat-topic--01'] = openChainOnePr();
      when(() => p.repo.isAncestor(any(), any()))
          .thenAnswer((_) async => false);
      const InProgress(
        chain: '02',
        key: '02-01/red',
        role: 'test-writer',
        rung: 0,
        attempt: 1,
        session: 's-2',
        model: 'm',
        effort: 'e',
      ).save(p.u.paths.inProgress, files: p.u.files);

      expect(await p.preflight.preflight(), isTrue);
      verifyNever(() => p.repo.merge(any(), message: any(named: 'message')));
      expect(
        p.u.log,
        contains(
          '  feat-topic--02 is behind origin/feat-topic--01; '
          'the next restack merges it',
        ),
      );
      expect(
        p.u.log,
        isNot(contains('  chain 02: merged origin/feat-topic--01')),
      );
    },
  );

  test(
    'in a fresh chain the base is merged before the start commit is made (A17)',
    () async {
      final PreflightUnit p = PreflightUnit()..happy();
      when(p.committer.refreshCommits).thenAnswer((_) async {});
      when(() => p.repo.isAncestor(any(), 'HEAD'))
          .thenAnswer((_) async => false);
      when(() => p.repo.merge(any(), message: any(named: 'message')))
          .thenAnswer((_) async => MergeOutcome.merged);
      when(
        () => p.repo.commit(
          subject: any(named: 'subject'),
          body: any(named: 'body'),
          trailers: any(named: 'trailers'),
          scope: any(named: 'scope'),
        ),
      ).thenAnswer((_) async => 'abc12345');

      expect(await p.preflight.preflight(), isTrue);
      verifyInOrder(<dynamic Function()>[
        () => p.repo.merge(
          'origin/feat-topic',
          message: 'Merge origin/feat-topic into feat-topic--01',
        ),
        () => p.repo.commit(
          subject: 'chore(topic): start chain 01',
          body: any(named: 'body'),
          trailers: any(named: 'trailers'),
          scope: any(named: 'scope'),
        ),
      ]);
    },
  );
}
