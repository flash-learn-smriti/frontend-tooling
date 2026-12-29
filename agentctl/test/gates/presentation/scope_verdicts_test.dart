import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/scope_verdicts.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kOther = 'packages/demo/test/other_test.dart';
const String _kSecond = 'packages/demo/test/second_test.dart';
const String _kPlanned = 'packages/demo/test/answer_01_01_test.dart';

void main() {
  late Fixture f;

  setUp(() async {
    f = (await Fixture.create())..write(_kOther, 'void main() {}\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'other']);
  });
  tearDown(() => f.dispose());

  Future<List<String>> outside(
    List<Change> changes, {
    String tdd = 'strict',
    String extra = '',
  }) async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01', tdd: tdd, extra: extra),
    );
    final StepContext ctx = await StepContext.load(
      f.ws,
      'topic',
      '01-01',
      git: gitFor(f.ws),
    );
    return outsideTestsVerdict(ctx, changes);
  }

  test('a refactor step may change test files outside its tests', () async {
    f.write(_kOther, 'void main() {\n}\n');
    expect(
      await outside(const <Change>[Change('M', _kOther)], tdd: 'refactor'),
      isEmpty,
    );
  });

  test(
    'a strict step names each test file outside its tests, in change order',
    () async {
      f
        ..write(_kOther, 'void main() {\n}\n')
        ..write(_kSecond, "void main() {\n  test('x', () {});\n}\n");
      expect(
        await outside(const <Change>[
          Change('M', _kOther),
          Change('A', _kSecond),
        ]),
        <String>[_kOther, _kSecond],
      );
    },
  );

  test('a test file the step lists in tests: is not outside tests', () async {
    f.write(_kPlanned, "void main() {\n  test('answers 42', () {});\n}\n");
    expect(await outside(const <Change>[Change('A', _kPlanned)]), isEmpty);
  });

  test('a test file under test/support/ is not outside tests', () async {
    const String support = 'packages/demo/test/support/fake_test.dart';
    f.write(support, 'void main() {}\n');
    expect(await outside(const <Change>[Change('A', support)]), isEmpty);
  });

  test(
    'a test file of a package the step does not touch is not outside tests',
    () async {
      const String elsewhere = 'apps/smriti/test/home_test.dart';
      f.write(elsewhere, 'void main() {}\n');
      expect(await outside(const <Change>[Change('A', elsewhere)]), isEmpty);
    },
  );

  test('a lib file is never a test file outside tests', () async {
    f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    expect(
      await outside(const <Change>[Change('M', 'packages/demo/lib/demo.dart')]),
      isEmpty,
    );
  });

  test(
    'a removes: tests step may drop a case from a test file outside its tests',
    () async {
      f.write(
        _kSecond,
        "void main() {\n  test('kept', () {});\n  test('gone', () {});\n}\n",
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'second']);
      f.write(_kSecond, "void main() {\n  test('kept', () {});\n}\n");
      expect(
        await outside(const <Change>[
          Change('M', _kSecond),
        ], extra: 'removes:\n  tests: ["gone"]\n'),
        isEmpty,
      );
    },
  );

  test(
    'a removes: tests step that also renames a case is outside tests',
    () async {
      f.write(
        _kSecond,
        "void main() {\n  test('kept', () {});\n  test('gone', () {});\n}\n",
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'second']);
      f.write(
        _kSecond,
        "void main() {\n  test('kept', () {});\n  test('renamed', () {});\n}\n",
      );
      expect(
        await outside(const <Change>[
          Change('M', _kSecond),
        ], extra: 'removes:\n  tests: ["gone"]\n'),
        <String>[_kSecond],
      );
    },
  );

  test(
    'a test change outside the step packages does not move a case',
    () async {
      const String elsewhere = 'apps/smriti/test/home_test.dart';
      f
        ..write(
          _kPlanned,
          "void main() {\n  test('kept', () {});\n  test('lost', () {});\n}\n",
        )
        ..write(elsewhere, "void main() {\n  test('other', () {});\n}\n");
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'base']);
      f
        ..write(_kPlanned, "void main() {\n  test('kept', () {});\n}\n")
        ..write(
          elsewhere,
          "void main() {\n  test('other', () {});\n  test('lost', () {});\n}\n",
        );
      expect(
        await outside(const <Change>[
          Change('M', _kPlanned),
          Change('M', elsewhere),
        ]),
        isEmpty,
      );
    },
  );
}
