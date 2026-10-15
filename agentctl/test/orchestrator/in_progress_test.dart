import 'dart:convert';

import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:test/test.dart';

void main() {
  InProgress record({DateTime? savedAt}) => InProgress(
    chain: '01',
    key: '01-01/green',
    role: 'implementer',
    rung: 2,
    attempt: 3,
    session: 's',
    model: 'sonnet',
    effort: 'medium',
    savedAt: savedAt,
  );

  const withoutSavedAt =
      '{"chain":"01","key":"01-01/green","role":"implementer","rung":2,'
      '"attempt":3,"session":"s","model":"sonnet","effort":"medium"';

  test('toJson writes chain, key, role, rung, attempt, session, model, '
      'effort, savedAt in order with savedAt as UTC ISO (A6)', () {
    final at = DateTime.utc(2026, 10, 4, 12, 7);
    expect(
      jsonEncode(record(savedAt: at).toJson()),
      '$withoutSavedAt,"savedAt":"2026-10-04T12:07:00.000Z"}',
    );
  });

  test('toJson omits savedAt when null (A6)', () {
    expect(jsonEncode(record().toJson()), '$withoutSavedAt}');
  });

  test('fromJson reads an old record without savedAt (A10)', () {
    final r = InProgress.fromJson(
      jsonDecode('$withoutSavedAt}') as Map<String, Object?>,
    );
    expect(r, record());
    expect(r.savedAt, isNull);
  });

  test('fromJson then toJson round-trips a full record (A10)', () {
    const text = '$withoutSavedAt,"savedAt":"2026-10-04T12:07:00.000Z"}';
    final r = InProgress.fromJson(jsonDecode(text) as Map<String, Object?>);
    expect(r.savedAt, DateTime.utc(2026, 10, 4, 12, 7));
    expect(jsonEncode(r.toJson()), text);
  });

  test('two records with the same fields are equal and copyWith changes one '
      'field (A10)', () {
    expect(record(), record());
    expect(record().hashCode, record().hashCode);
    final changed = record().copyWith(attempt: 4);
    expect(changed, isNot(record()));
    expect(changed.attempt, 4);
    expect(changed.session, 's');
  });
}
