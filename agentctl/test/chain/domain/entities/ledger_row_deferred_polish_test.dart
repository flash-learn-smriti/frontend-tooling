import 'dart:convert';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:test/test.dart';

void main() {
  test('a deferred polish row carries its rule and file in the JSON (A3)', () {
    const LedgerRow row = LedgerRow.deferred(
      stage: 'polish',
      id: '01-02',
      reason: 'frozen by 01-03',
      rule: 'smriti/comments',
      file: 'lib/a.dart',
    );

    expect(
      jsonEncode(row.toJson()),
      '{"kind":"deferred","stage":"polish","id":"01-02",'
      '"reason":"frozen by 01-03","rule":"smriti/comments",'
      '"file":"lib/a.dart"}',
    );
  });

  test('a deferred row with no rule or file keeps the old JSON (A3)', () {
    const LedgerRow row = LedgerRow.deferred(
      stage: 'quality',
      id: 'Q2',
      reason: 'later',
    );

    expect(
      jsonEncode(row.toJson()),
      '{"kind":"deferred","stage":"quality","id":"Q2","reason":"later"}',
    );
  });

  test(
    'a deferred row round-trips its rule and file through fromJson (A3)',
    () {
      final LedgerRow row = LedgerRow.fromJson(<String, Object?>{
        'kind': 'deferred',
        'stage': 'polish',
        'id': '01-02',
        'reason': 'r',
        'rule': 'smriti/comments',
        'file': 'lib/a.dart',
      });

      expect(
        row,
        isA<DeferredRow>()
            .having((DeferredRow d) => d.rule, 'rule', 'smriti/comments')
            .having((DeferredRow d) => d.file, 'file', 'lib/a.dart'),
      );
    },
  );
}
