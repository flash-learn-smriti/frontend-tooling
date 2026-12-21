import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:test/test.dart';

import '../../../support/preflight_unit.dart';

void main() {
  late PreflightUnit p;

  test('preflight logs the next unit and returns true (A17)', () async {
    p = PreflightUnit()..happy();

    expect(await p.preflight.preflight(), isTrue);
    expect(p.u.log, contains('  next: 01-01/red'));
  });

  test('a current.json for a non-next unit key throws naming the interrupted phase and next unit (A17)', () async {
    p = PreflightUnit()..happy();
    const InProgress(
      chain: '01',
      key: '01-02/green',
      role: 'implementer',
      rung: 0,
      attempt: 1,
      session: 's-1',
      model: 'm',
      effort: 'e',
    ).save(p.u.paths.inProgress, files: p.u.files);

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(
            contains('the interrupted phase is 01-02/green'),
            contains('the next unit of work is 01-01/red'),
          ),
        ),
      ),
    );
  });

  test('a chain PR already found is reused, not opened again (A17)', () async {
    p = PreflightUnit()..happy();
    p.github.prs['feat-topic--01'] = const PullRequest(
      9,
      'https://pr/feat-topic--01',
      'OPEN',
      isDraft: true,
      base: 'feat-topic',
      body: 'body',
    );

    expect(await p.preflight.preflight(), isTrue);
    expect(p.github.calls, isNot(contains('createPr')));
  });

  test('a valid override deletes the halt record and becomes the pending override (A17)', () async {
    final GateOverride override = GateOverride('01-01/red', 'flaky');
    p = PreflightUnit(gateOverride: override)..happy();
    await p.saveHalt();

    expect(await p.preflight.preflight(), isTrue);
    expect(p.u.files.exists(p.u.paths.halt('01')), isFalse);
    expect(p.u.store.value.pendingOverride, same(override));
  });

  test('a re-run with an override for the halted unit does not stop as nothing changed (A17)', () async {
    p = PreflightUnit(gateOverride: GateOverride('01-01/red', 'flaky'))
      ..happy();
    await p.saveHalt();

    await expectLater(p.preflight.preflight(), completion(isTrue));
    expect(
      p.u.log,
      isNot(contains(contains('nothing changed since this halt'))),
    );
  });
}
