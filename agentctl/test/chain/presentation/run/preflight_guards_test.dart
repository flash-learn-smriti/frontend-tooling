import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/preflight_unit.dart';

void main() {
  late PreflightUnit p;

  void seedSteps(String Function(String id) text) {
    for (var s = 1; s <= 2; s++) {
      p.u.files.write(
        '/w/docs/specs/topic/chains/01-first/01-0$s-first.md',
        text('01-0$s'),
      );
    }
  }

  Matcher gateError(Object message) =>
      isA<GateError>().having((e) => e.message, 'message', message);

  test("a plan with a plan-check issue throws 'plan-check failed:' listing the issue indented, before any git call (A17)", () async {
    p = PreflightUnit()..happy();
    seedSteps((id) => stepFile(id: id, tdd: 'bogus'));

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        gateError(
          allOf(
            startsWith('plan-check failed:\n  '),
            contains('tdd must be one of'),
          ),
        ),
      ),
    );
    verifyNever(() => p.git.branch());
    expect(p.github.calls, isEmpty);
  });

  test("a chain whose steps are all runner: human throws 'chain 01 is run by hand — follow its step files' before any git or GitHub call (A17)", () async {
    p = PreflightUnit()..happy();
    seedSteps((id) => stepFile(id: id, extra: 'runner: human\n'));

    await expectLater(
      p.preflight.preflight(),
      throwsA(gateError('chain 01 is run by hand — follow its step files')),
    );
    verifyNever(() => p.git.branch());
    expect(p.github.calls, isEmpty);
  });

  test("on a branch other than the feature branch, the chain branch or a clean lower chain branch, preflight throws 'run the chain from the feature worktree' (A17)", () async {
    p = PreflightUnit()..happy();
    when(() => p.git.branch()).thenAnswer((_) async => right('elsewhere'));

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        gateError(
          allOf(
            contains('on "elsewhere"'),
            contains('run the chain from the feature worktree'),
          ),
        ),
      ),
    );
    expect(p.github.calls, isEmpty);
  });

  test("on feat-topic--01 with a clean tree, chain 02's preflight goes on and switches to feat-topic--02 (A17)", () async {
    p = PreflightUnit(chainNumber: 2, chains: 2)..happy();
    when(() => p.git.branch()).thenAnswer((_) async => right('feat-topic--01'));
    p.github.prs['feat-topic--01'] = const PullRequest(
      1,
      'https://pr/feat-topic--01',
      'OPEN',
      base: 'feat-topic',
      head: 'feat-topic--01',
    );

    expect(await p.preflight.preflight(), isTrue);
    verify(
      () => p.git.out([
        'switch',
        '-c',
        'feat-topic--02',
        'origin/feat-topic--01',
      ]),
    ).called(1);
  });

  test("uncommitted changes with no current.json of this chain throw 'uncommitted changes and no interrupted phase to resume' listing them (A17)", () async {
    p = PreflightUnit()..happy();
    when(() => p.repo.pending()).thenAnswer(
      (_) async => [const Change('M', 'a.dart'), const Change('A', 'b.dart')],
    );

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        gateError(
          allOf(
            contains('uncommitted changes and no interrupted phase to resume'),
            contains('  M a.dart'),
            contains('  A b.dart'),
          ),
        ),
      ),
    );
  });

  test("uncommitted changes with this chain's current.json go on and log the next unit as resuming its role and session (A17)", () async {
    p = PreflightUnit()..happy();
    when(() => p.repo.pending())
        .thenAnswer((_) async => [const Change('M', 'a.dart')]);
    const InProgress(
      chain: '01',
      key: '01-01/red',
      role: 'test-writer',
      rung: 0,
      attempt: 1,
      session: 's-1',
      model: 'm',
      effort: 'e',
    ).save(p.u.paths.inProgress, files: p.u.files);

    expect(await p.preflight.preflight(), isTrue);
    expect(
      p.u.log,
      contains('  next: 01-01/red (resuming test-writer, session s-1)'),
    );
  });
}
