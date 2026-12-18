import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:test/test.dart';

HaltRecord halt({
  String key = '01-01/red',
  String where = '01-01/red',
  bool overridable = true,
}) => HaltRecord(
  key: key,
  where: where,
  reason: 'gate said no',
  head: 'abc',
  tree: 'def',
  plan: 'ghi',
  report: 'jkl',
  exhausted: true,
  overridable: overridable,
);

void main() {
  test("a blank or whitespace reason is refused with 'an override needs a "
      "reason' (A14)", () {
    for (final String reason in <String>['', '   ', '\n\t ']) {
      expect(
        GateOverride('01-01/red', reason).problem(halt()),
        contains('an override needs a reason'),
      );
    }
  });

  test('chain-gate and 01-01/snap are refused naming the key; '
      '01-01/red, green, polish, check pass (A14)', () {
    for (final String key in <String>['chain-gate', '01-01/snap']) {
      final String? problem = GateOverride(key, 'why').problem(halt(key: key));
      expect(problem, contains('cannot override "$key"'));
    }
    for (final String gate in <String>['red', 'green', 'polish', 'check']) {
      final String key = '01-01/$gate';
      expect(
        GateOverride(key, 'why').problem(halt(key: key, where: key)),
        isNull,
      );
    }
  });

  test("with no halt on record the override is refused with 'no halt on "
      "record for 01-01/red' (A14)", () {
    expect(
      GateOverride('01-01/red', 'why').problem(null),
      contains('no halt on record for 01-01/red'),
    );
  });

  test('a halt about 01-01/red refuses an override of 01-01/green, naming '
      '01-01/red (A14)', () {
    expect(
      GateOverride('01-01/green', 'why').problem(halt()),
      contains('the halt on record is about 01-01/red'),
    );
  });

  test('a halt that is not overridable is refused as not a gate verdict '
      '(A14)', () {
    expect(
      GateOverride('01-01/red', 'why').problem(halt(overridable: false)),
      allOf(contains('is not a gate verdict'), contains('gate said no')),
    );
  });

  test('overridable halt has no problem; require throws GateError otherwise; '
      'whitespace collapsed (A14)', () {
    final GateOverride override = GateOverride(
      '01-01/red',
      '  too \n  strict  ',
    );
    expect(override.reason, 'too strict');
    expect(override.problem(halt()), isNull);
    override.require(halt());

    final GateOverride refused = GateOverride('01-01/red', 'why');
    expect(
      () => refused.require(null),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          refused.problem(null),
        ),
      ),
    );
  });
}
