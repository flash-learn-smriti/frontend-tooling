import 'package:agentctl/src/chain/presentation/run/preflight.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/preflight_unit.dart';

void main() {
  late PreflightUnit p;

  test("a halt record matching HEAD, tree and step file logs its report, 'nothing changed since this halt' and RETRY=1 and throws HaltRepeated with no GitHub call, keeping the record (A17)", () async {
    p = PreflightUnit()..happy();
    await p.saveHalt();

    await expectLater(p.preflight.preflight(), throwsA(isA<HaltRepeated>()));

    expect(p.u.log, contains('the halt report'));
    expect(
      p.u.log,
      contains(
        allOf(contains('nothing changed since this halt'), contains('RETRY=1')),
      ),
    );
    expect(p.github.calls, isEmpty);
    expect(p.u.files.exists(p.u.paths.halt('01')), isTrue);
  });

  test('a halt record whose head no longer matches is stale: preflight goes on and deletes it (A17)', () async {
    p = PreflightUnit()..happy();
    await p.saveHalt();
    p.answerGit('h2');

    await p.preflight.preflight();

    expect(p.u.files.exists(p.u.paths.halt('01')), isFalse);
  });

  test("a stale halt with uncommitted changes and no current.json throws 'uncommitted changes' and keeps the record (A17)", () async {
    p = PreflightUnit()..happy();
    await p.saveHalt();
    p.answerGit('h2');
    when(() => p.repo.pending())
        .thenAnswer((_) async => [const Change('M', 'lib/a.dart')]);

    await expectLater(
      p.preflight.preflight(),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          contains('uncommitted changes'),
        ),
      ),
    );
    expect(p.u.files.exists(p.u.paths.halt('01')), isTrue);
  });

  test("with retry, a matching halt sets retryUnit to its where and retryExhausted to its exhausted, and preflight deletes the record (A17)", () async {
    p = PreflightUnit(retry: true)..happy();
    await p.saveHalt(exhausted: true);

    await p.preflight.preflight();

    expect(p.u.store.value.retryUnit, '01-01/red');
    expect(p.u.store.value.retryExhausted, isTrue);
    expect(p.u.files.exists(p.u.paths.halt('01')), isFalse);
  });

  test('with retry, a stale halt leaves retryUnit null (A17)', () async {
    p = PreflightUnit(retry: true)..happy();
    await p.saveHalt(exhausted: true);
    p.answerGit('h2');

    await p.preflight.preflight();

    expect(p.u.store.value.retryUnit, isNull);
  });

  test("a damaged halt record is set aside and preflight goes on, leaving chain 02's record alone (A17)", () async {
    p = PreflightUnit()..happy();
    p.answerGit('h1');
    p.u.files
      ..write(p.u.paths.halt('01'), '{"trunc')
      ..write(p.u.paths.halt('02'), 'other chain');

    await p.preflight.preflight();

    final name = p.u.paths.halt('01');
    expect(p.u.files.exists(name), isFalse);
    expect(
      p.u.files
          .list(name.substring(0, name.lastIndexOf('/')))
          .orThrow()
          .map((e) => e.path.split('/').last),
      contains(startsWith('halt-01.json.corrupt-')),
    );
    expect(p.u.files.read(p.u.paths.halt('02')).orThrow(), 'other chain');
  });
}
