import 'package:agentctl/src/core/layout/line_cap.dart';
import 'package:test/test.dart';

void main() {
  test('a 401-line file not on the allowlist is reported (A8)', () {
    expect(lineCapIssues({'lib/src/a.dart': 401}, allowlist: {}), [
      'lib/src/a.dart: 401 lines (cap 400)',
    ]);
  });

  test('a 400-line file passes (A8)', () {
    expect(lineCapIssues({'lib/src/a.dart': 400}, allowlist: {}), isEmpty);
  });

  test('an allowlisted file over the cap passes (A8)', () {
    expect(
      lineCapIssues(
        {'lib/src/big.dart': 3894},
        allowlist: {'lib/src/big.dart'},
      ),
      isEmpty,
    );
  });

  test('an allowlisted file at or under the cap is reported stale (A8)', () {
    expect(
      lineCapIssues(
        {'lib/src/a.dart': 400, 'lib/src/b.dart': 12},
        allowlist: {'lib/src/a.dart', 'lib/src/b.dart'},
      ),
      unorderedEquals([
        'lib/src/a.dart: stale allowlist entry',
        'lib/src/b.dart: stale allowlist entry',
      ]),
    );
  });

  test('an allowlisted path missing from the tree is reported stale (A8)', () {
    expect(
      lineCapIssues({'lib/src/a.dart': 10}, allowlist: {'lib/src/gone.dart'}),
      ['lib/src/gone.dart: stale allowlist entry'],
    );
  });

  test('a generated file over the cap is ignored (A8)', () {
    final generated = 'lib/src/model.${'g'}.dart';
    expect(lineCapIssues({generated: 5000}, allowlist: {}), isEmpty);
  });
}
