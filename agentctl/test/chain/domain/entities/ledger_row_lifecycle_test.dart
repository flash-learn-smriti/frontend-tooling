import 'dart:convert';

import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:test/test.dart';

String _json(LedgerRow row) => jsonEncode(row.toJson());

void main() {
  test('run_start encodes as kind only and run_end writes exit only when '
      'given (A6)', () {
    expect(_json(const LedgerRow.runStart()), '{"kind":"run_start"}');
    expect(_json(const LedgerRow.runEnd()), '{"kind":"run_end"}');
    expect(
      _json(const LedgerRow.runEnd(exit: 0)),
      '{"kind":"run_end","exit":0}',
    );
    expect(
      _json(const LedgerRow.runEnd(exit: 75)),
      '{"kind":"run_end","exit":75}',
    );
  });

  test('launch, interrupted, sleep and override encode their keys in order '
      '(A6)', () {
    expect(
      _json(
        const LedgerRow.launch(
          key: '01-02/green',
          role: 'implementer',
          rung: 2,
          attempt: 3,
          model: 'sonnet',
          effort: 'high',
          session: 's-1',
          launch: 'l-1',
        ),
      ),
      '{"kind":"launch","key":"01-02/green","role":"implementer","rung":2,'
      '"attempt":3,"model":"sonnet","effort":"high","session":"s-1",'
      '"launch":"l-1"}',
    );
    expect(
      _json(const LedgerRow.interrupted(key: '01-02/green')),
      '{"kind":"interrupted","key":"01-02/green"}',
    );
    expect(
      _json(const LedgerRow.sleep(key: '01-02/green', seconds: 90)),
      '{"kind":"sleep","key":"01-02/green","seconds":90}',
    );
    expect(
      _json(const LedgerRow.override(key: '01-02/green', reason: 'why')),
      '{"kind":"override","key":"01-02/green","reason":"why"}',
    );
  });

  test('two Usages with the same four counts are equal and hash alike '
      '(A10)', () {
    const Usage a = Usage(input: 1, output: 2, cacheRead: 3, cacheWrite: 4);
    const Usage b = Usage(input: 1, output: 2, cacheRead: 3, cacheWrite: 4);
    expect(a == b, isTrue);
    expect(a.hashCode, b.hashCode);
    expect(a == const Usage(input: 1, output: 2, cacheRead: 3), isFalse);
    expect(a == const Usage(input: 1, output: 2, cacheWrite: 4), isFalse);
  });

  test('watchdog and gateWatchdog both carry kind watchdog with their own '
      'shapes (A6)', () {
    expect(
      _json(
        const LedgerRow.watchdog(
          key: '01-02/green',
          role: 'implementer',
          limit: 'idle',
          session: 's-1',
        ),
      ),
      '{"kind":"watchdog","key":"01-02/green","role":"implementer",'
      '"limit":"idle","session":"s-1"}',
    );
    expect(
      _json(
        const LedgerRow.gateWatchdog(
          key: '01-02/green',
          gate: 'dart test',
          seconds: 600,
        ),
      ),
      '{"kind":"watchdog","key":"01-02/green","limit":"gate",'
      '"gate":"dart test","seconds":600}',
    );
  });

  test('pass writes last_failure only when there was one (A6)', () {
    expect(
      _json(const LedgerRow.pass(key: '01-02/green', rung: 2)),
      '{"kind":"pass","key":"01-02/green","rung":2}',
    );
    expect(
      _json(
        const LedgerRow.pass(key: '01-02/green', rung: 2, lastFailure: 'boom'),
      ),
      '{"kind":"pass","key":"01-02/green","rung":2,"last_failure":"boom"}',
    );
  });

  test('no_progress encodes key, rung, fingerprint, action (A6)', () {
    expect(
      _json(
        const LedgerRow.noProgress(
          key: '01-02/green',
          rung: 1,
          fingerprint: 'abc',
          action: 'skip',
        ),
      ),
      '{"kind":"no_progress","key":"01-02/green","rung":1,'
      '"fingerprint":"abc","action":"skip"}',
    );
  });
}
