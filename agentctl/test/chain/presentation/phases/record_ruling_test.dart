import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/presentation/phases/record_ruling.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const Map<String, Object?> dispute = <String, Object?>{
  'gate': 'check',
  'claim': 'S',
};

Map<String, Object?> ruling(String verdict) => <String, Object?>{
  'verdict': verdict,
  'reasoning': 'because',
};

void main() {
  late RunUnit u;
  late RunRecords records;

  setUpAll(() => registerFallbackValue(<String, Object?>{}));

  setUp(() {
    u = RunUnit();
    records = RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      clock: u.clock,
    );
  });

  test('returns the dispute and ruling, and saves them under the step', () {
    final Map<String, Object?> disputes = <String, Object?>{};

    final Map<String, Object?> saved = recordRuling(
      ledger: u.ledger,
      records: records,
      disputes: disputes,
      ruling: DisputeVerdict(
        step: '01-01',
        dispute: dispute,
        verdict: ruling('test_wrong'),
      ),
    );

    expect(saved, <String, Object?>{
      'dispute': dispute,
      'ruling': ruling('test_wrong'),
    });
    expect(disputes['01-01'], <Object?>[saved]);
    expect(records.disputes()['01-01'], <Object?>[saved]);
    final List<RulingRow> rows = u.ledger
        .rows()
        .whereType<RulingRow>()
        .toList();
    expect(rows.single.step, '01-01');
    expect(rows.single.verdict, 'test_wrong');
  });

  test('a second ruling for the same step is appended after the first', () {
    final Map<String, Object?> disputes = <String, Object?>{};

    recordRuling(
      ledger: u.ledger,
      records: records,
      disputes: disputes,
      ruling: DisputeVerdict(
        step: '01-01',
        dispute: dispute,
        verdict: ruling('test_wrong'),
      ),
    );
    recordRuling(
      ledger: u.ledger,
      records: records,
      disputes: disputes,
      ruling: DisputeVerdict(
        step: '01-01',
        dispute: const <String, Object?>{'gate': 'green', 'claim': 'T'},
        verdict: ruling('spec_wrong'),
      ),
    );

    final List<Object?> list = disputes['01-01']! as List<Object?>;
    expect(list, hasLength(2));
    expect((list[0]! as Map<String, Object?>)['ruling'], ruling('test_wrong'));
    expect((list[1]! as Map<String, Object?>)['ruling'], ruling('spec_wrong'));
    expect(u.ledger.rows().whereType<RulingRow>(), hasLength(2));
  });

  test('the ruling row is recorded before the disputes are saved', () {
    final MockRunRecords mock = MockRunRecords();
    int rowsAtSave = -1;
    when(() => mock.saveDisputes(any())).thenAnswer((_) {
      rowsAtSave = u.ledger.rows().whereType<RulingRow>().length;
    });

    recordRuling(
      ledger: u.ledger,
      records: mock,
      disputes: <String, Object?>{},
      ruling: DisputeVerdict(
        step: '01-01',
        dispute: dispute,
        verdict: ruling('implementer_wrong'),
      ),
    );

    expect(rowsAtSave, 1);
    verify(() => mock.saveDisputes(any())).called(1);
  });
}
