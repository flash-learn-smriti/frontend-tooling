import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/preflight_unit.dart';

void main() {
  late PreflightUnit p;

  PullRequest chain01({bool draft = false, String state = 'OPEN'}) =>
      PullRequest(
        1,
        'https://pr/feat-topic--01',
        state,
        isDraft: draft,
        base: 'feat-topic',
        headOid: 'oid1',
      );

  setUp(() {
    p = PreflightUnit(chains: 2, chainNumber: 2)..happy();
    p.github.prs['feat-topic--01'] = chain01();
  });

  void behindBase(MergeOutcome? outcome) {
    when(() => p.repo.isAncestor(any(), 'HEAD')).thenAnswer((_) async => false);
    if (outcome != null) {
      when(() => p.repo.merge(any(), message: any(named: 'message')))
          .thenAnswer((_) async => outcome);
    }
  }

  void startChain() {
    when(() => p.git.run(any(that: contains('rev-parse'))))
        .thenAnswer((_) async => right(const ProcResult(0, '', '')));
    when(() => p.git.out(any(that: contains('log')))).thenAnswer(
      (_) async => right(
        'abcdef01\x1fchain 02 red\x1fchain 02 red\n\n'
        'Agent-Topic: topic\nAgent-Chain: 02\nAgent-Step: 02-01\n'
        'Agent-Phase: red\x1e',
      ),
    );
  }

  Matcher gateError(Matcher message) =>
      isA<GateError>().having((e) => e.message, 'message', message);

  test("chain 02 with chain 01's PR ready switches to feat-topic--02 from origin/feat-topic--01, opens its PR on feat-topic--01 and sets the stack line 'Stacked on chain 01 #1' (A17)", () async {
    await p.preflight.preflight();

    verify(
      () => p.git.out([
        'switch',
        '-c',
        'feat-topic--02',
        'origin/feat-topic--01',
      ]),
    ).called(1);
    expect(p.github.prs['feat-topic--02']?.base, 'feat-topic--01');
    expect(p.u.store.value.stackLine, 'Stacked on chain 01 #1');
  });

  test("chain 02 with chain 01's PR a draft throws naming that PR's URL before any switch or PR (A17)", () async {
    p.github.prs['feat-topic--01'] = chain01(draft: true);

    await expectLater(
      p.preflight.preflight(),
      throwsA(gateError(contains('https://pr/feat-topic--01'))),
    );
    verifyNever(
      () => p.git.out(
        any(that: allOf(contains('switch'), contains('feat-topic--02'))),
      ),
    );
    verifyNever(
      () => p.git.out(any(that: allOf(contains('switch'), contains('-c')))),
    );
    expect(p.github.calls, isNot(contains('createPr')));
  });

  test('preflight asks GitHub for the chain PRs once and never for a single PR (A17)', () async {
    await p.preflight.preflight();

    expect(p.github.calls.where((c) => c == 'findPrs'), hasLength(1));
    expect(p.github.calls, isNot(contains('findPr')));
  });

  test('a started chain behind its base only has its PR retargeted, logs that the next restack merges it, and merges nothing (A17)', () async {
    startChain();
    p.github.prs['feat-topic--01'] = chain01(state: 'MERGED');
    p.github.prs['feat-topic--02'] = const PullRequest(
      2,
      'https://pr/feat-topic--02',
      'OPEN',
      base: 'feat-topic--01',
    );
    when(() => p.repo.remoteBranchExists('feat-topic--02'))
        .thenAnswer((_) async => true);
    behindBase(null);

    await p.preflight.preflight();

    expect(p.github.prs['feat-topic--02']?.base, 'feat-topic');
    expect(
      p.u.log,
      contains(
        '  feat-topic--02 is behind origin/feat-topic; '
        'the next restack merges it',
      ),
    );
    verifyNever(() => p.repo.merge(any(), message: any(named: 'message')));
  });

  test("an unstarted chain behind its base merges it with 'Merge <base> into <branch>' (A17)", () async {
    behindBase(MergeOutcome.merged);

    await p.preflight.preflight();

    verify(
      () => p.repo.merge(
        'origin/feat-topic--01',
        message: 'Merge origin/feat-topic--01 into feat-topic--02',
      ),
    ).called(1);
  });

  test("a conflicting merge of the base throws 'merging <base> into <branch> conflicts' (A17)", () async {
    behindBase(MergeOutcome.conflict);

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        gateError(
          contains(
            'merging origin/feat-topic--01 into feat-topic--02 conflicts',
          ),
        ),
      ),
    );
  });
}
