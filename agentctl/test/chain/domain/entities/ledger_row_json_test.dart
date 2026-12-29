import 'dart:convert';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:test/test.dart';

String _json(LedgerRow row) => jsonEncode(row.toJson());

void main() {
  test('warning encodes where and message in order', () {
    expect(
      _json(const LedgerRow.warning(where: 'quality', message: 'slow gate')),
      '{"kind":"warning","where":"quality","message":"slow gate"}',
    );
  });

  test('a gate watchdog encodes as a watchdog with limit gate, its gate and '
      'seconds', () {
    expect(
      _json(
        const LedgerRow.gateWatchdog(
          key: '01-01/green',
          gate: 'check',
          seconds: 600,
        ),
      ),
      '{"kind":"watchdog","key":"01-01/green","limit":"gate",'
      '"gate":"check","seconds":600}',
    );
  });
}
