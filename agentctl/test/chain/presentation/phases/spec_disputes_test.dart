import 'package:agentctl/src/chain/presentation/phases/spec_disputes.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/plan/domain/entities/amendment.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockPlanAmender amender;
  late MockSpecIssues issues;
  late RunRecords records;
  late SpecDisputes disputes;

  const Map<String, Object?> dispute = <String, Object?>{'claim': 'c'};
  const Map<String, Object?> verdict = <String, Object?>{
    'verdict': 'spec_wrong',
    'authority': 'a',
    'reasoning': 'r',
    'instructions': 'i',
  };
  const Amendment amendment = Amendment(
    summary: 's',
    edits: <String, String>{'p': 'x'},
  );

  setUpAll(() {
    registerFallbackValue(RunUnit().step('01-01'));
    registerFallbackValue(amendment);
  });

  setUp(() {
    u = RunUnit();
    amender = MockPlanAmender();
    issues = MockSpecIssues();
    records =
        RunRecords(
          ctx: u.ctx,
          store: u.store,
          ws: u.ws,
          paths: u.paths,
          clock: u.clock,
        )..saveDisputes(<String, Object?>{
          '01-01': <Map<String, Map<String, Object?>>>[
            <String, Map<String, Object?>>{
              'dispute': dispute,
              'ruling': verdict,
            },
          ],
        });
    when(() => amender.propose(any(), any(), any(), phase: any(named: 'phase')))
        .thenAnswer((_) async => right(amendment));
    when(() => amender.apply(any(), any()))
        .thenAnswer((_) async => right('abc12345deadbeef'));
    when(
      () => issues.openSpecDefect(
        any(),
        any(),
        any(),
        notAmended: any(named: 'notAmended'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => issues.openAmended(
        any(),
        any(),
        any(),
        sha: any(named: 'sha'),
        summary: any(named: 'summary'),
      ),
    ).thenAnswer((_) async {});
    disputes = SpecDisputes(
      ctx: u.ctx,
      store: u.store,
      amender: amender,
      issues: issues,
      records: records,
    );
  });

  Future<Map<String, Object?>> amend({String phase = 'green'}) =>
      disputes.amend(u.step('01-01'), dispute, verdict, phase: phase);

  test('a step with an amend commit launches no amender and halts with one '
      'amendment per step (A5)', () async {
    u
      ..commit('1111111122222222', '01-01', 'amend')
      ..commit('aaaaaaaabbbbbbbb', '01-01', 'amend');

    await expectLater(
      amend(),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01 green')
            .having(
              (Halt h) => h.details,
              'details',
              endsWith(
                'Not amended: one amendment per step: 01-01 was amended '
                'in aaaaaaaa',
              ),
            ),
      ),
    );

    verifyNever(
      () => amender.propose(any(), any(), any(), phase: any(named: 'phase')),
    );
    verifyNever(() => amender.apply(any(), any()));
    verify(
      () => issues.openSpecDefect(
        any(),
        dispute,
        verdict,
        notAmended: 'one amendment per step: 01-01 was amended in aaaaaaaa',
      ),
    ).called(1);
  });

  test(
    'otherwise it proposes for the phase and applies the amendment (A1)',
    () async {
      u.commit('1111111122222222', '01-02', 'amend');

      await amend(phase: 'red');

      verify(() => amender.propose(any(), dispute, verdict, phase: 'red'))
          .called(1);
      verify(() => amender.apply(any(), amendment)).called(1);
    },
  );

  test("an applied amendment's sha and summary are stored in the step's last "
      'dispute entry (A2)', () async {
    records.saveDisputes(<String, Object?>{
      '01-01': <Map<String, Object>>[
        <String, String>{'dispute': 'old', 'ruling': 'old'},
        <String, Map<String, Object?>>{'dispute': dispute, 'ruling': verdict},
      ],
    });

    final Map<String, Object?> entry = await amend();

    const Map<String, String> stored = <String, String>{
      'sha': 'abc12345deadbeef',
      'summary': 's',
    };
    expect(entry['amendment'], stored);
    expect(entry['dispute'], dispute);
    final List<Map<String, Object?>> list =
        (records.disputes()['01-01']! as List<Object?>)
            .cast<Map<String, Object?>>();
    expect(list, hasLength(2));
    expect(list.first.containsKey('amendment'), isFalse);
    expect(list.last['amendment'], stored);
    expect(list.last['ruling'], verdict);
  });

  test('an applied amendment opens the amended issue with its sha and '
      'summary (A3)', () async {
    await amend();

    verify(
      () => issues.openAmended(
        any(),
        dispute,
        verdict,
        sha: 'abc12345deadbeef',
        summary: 's',
      ),
    ).called(1);
    verifyNever(
      () => issues.openSpecDefect(
        any(),
        any(),
        any(),
        notAmended: any(named: 'notAmended'),
      ),
    );
  });

  test('a refused proposal or apply opens a spec-defect issue marked Not '
      'amended (A13)', () async {
    Matcher halts(String where, String reason, {required bool flags}) =>
        throwsA(
          isA<Halt>()
              .having((Halt h) => h.where, 'where', where)
              .having(
                (Halt h) => h.reason,
                'reason',
                'the arbiter ruled the spec wrong; a spec-defect issue is '
                    'open',
              )
              .having(
                (Halt h) => h.details,
                'details',
                '**spec_wrong** (a): r\n\ni\n\nNot amended: $reason',
              )
              .having((Halt h) => h.overridable, 'overridable', flags)
              .having((Halt h) => h.deferrable, 'deferrable', flags),
        );

    when(() => amender.propose(any(), any(), any(), phase: any(named: 'phase')))
        .thenAnswer((_) async => left('R'));
    await expectLater(
      amend(phase: 'check'),
      halts('01-01 check', 'R', flags: true),
    );
    await expectLater(
      amend(phase: 'red'),
      halts('01-01 red', 'R', flags: true),
    );
    await expectLater(amend(), halts('01-01 green', 'R', flags: false));
    verifyNever(() => amender.apply(any(), any()));

    when(() => amender.propose(any(), any(), any(), phase: any(named: 'phase')))
        .thenAnswer((_) async => right(amendment));
    when(() => amender.apply(any(), any())).thenAnswer((_) async => left('A'));
    await expectLater(amend(), halts('01-01 green', 'A', flags: false));

    verify(
      () => issues.openSpecDefect(any(), dispute, verdict, notAmended: 'R'),
    ).called(3);
    verify(
      () => issues.openSpecDefect(any(), dispute, verdict, notAmended: 'A'),
    ).called(1);
    verifyNever(
      () => issues.openAmended(
        any(),
        any(),
        any(),
        sha: any(named: 'sha'),
        summary: any(named: 'summary'),
      ),
    );
    expect(
      (records.disputes()['01-01']! as List<Object?>)
          .cast<Map<String, Object?>>()
          .last['amendment'],
      isNull,
    );
  });
}
