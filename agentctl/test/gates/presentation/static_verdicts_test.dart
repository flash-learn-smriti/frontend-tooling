import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/static_verdicts.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

void main() {
  late Fixture f;
  setUp(() async {
    f = await Fixture.create();
  });
  tearDown(() => f.dispose());

  Future<void> stepWith({String extra = '', String tdd = 'strict'}) async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01', tdd: tdd, extra: extra),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-qm', 'plan', '--allow-empty']);
  }

  Future<void> commitRed() async {
    f.write('packages/demo/test/answer_01_01_test.dart', 'void main() {}\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
  }

  Future<StepContext> ctx() =>
      StepContext.load(f.ws, 'topic', '01-01', git: gitFor(f.ws));

  Future<StaticVerdicts> verdicts({
    String? configPath,
    bool selfHosting = false,
  }) async => staticVerdicts(
    await ctx(),
    configFiles: IoConfigFiles(f.ws.files),
    configPath: configPath,
    selfHosting: selfHosting,
  );

  group('staticVerdicts judges the step diff without running tests', () {
    test('a lib/ file outside files: is reported as outside_files', () async {
      await stepWith();
      await commitRed();
      f.write('packages/demo/lib/extra.dart', 'int extra() => 1;\n');
      final StaticVerdicts v = await verdicts();
      expect(v.outsideFiles, <String>['A packages/demo/lib/extra.dart']);
      expect(v.problems, <String>[
        'lib/ files outside files: A packages/demo/lib/extra.dart',
      ]);
      expect(v.data['outside_files'], v.outsideFiles);
    });

    test('a forbid: pattern matched in added lib/ lines is reported', () async {
      await stepWith(extra: 'forbid: ["print\\\\("]\n');
      await commitRed();
      f.write(
        'packages/demo/lib/demo.dart',
        'int answer() {\n  print(1);\n  return 42;\n}\n',
      );
      final StaticVerdicts v = await verdicts();
      expect(v.forbidden, hasLength(1));
      expect(v.forbidden.single, contains('print'));
      expect(v.problems, contains('1 forbid pattern(s) matched'));
    });

    test(
      'a forbid: pattern is reported once per pattern, on its first line',
      () async {
        await stepWith(extra: 'forbid: ["print"]\n');
        await commitRed();
        f.write(
          'packages/demo/lib/demo.dart',
          'int answer() {\n  print(1);\n  print(2);\n  return 42;\n}\n',
        );
        final StaticVerdicts v = await verdicts();
        expect(v.forbidden, <String>['/print/ matches: print(1);']);
      },
    );

    test(
      'a forbid_tests: pattern matched in added test/ lines is reported',
      () async {
        await stepWith(extra: 'forbid_tests: ["skip"]\n');
        await commitRed();
        f.write('packages/demo/test/extra_test.dart', '// skip me\n');
        final StaticVerdicts v = await verdicts();
        expect(v.forbidden, <String>['/skip/ matches: // skip me']);
        expect(v.problems, contains('1 forbid pattern(s) matched'));
      },
    );

    test(
      'a forbid_global: rule matched in added lib/ lines names its why',
      () async {
        await stepWith();
        await commitRed();
        f
          ..write(
            'tool/agentctl/config.yaml',
            'forbid_global:\n  - pattern: "Colors"\n    why: use ColorScheme\n',
          )
          ..write('packages/demo/lib/demo.dart', 'final c = Colors.blue;\n');
        final StaticVerdicts v = await verdicts();
        expect(v.forbidden, <String>[
          '/Colors/ matches: final c = Colors.blue; — use ColorScheme',
        ]);
      },
    );

    test('an import-only change to a lib/ file outside files is exempt in a '
        'refactor', () async {
      f.write('packages/demo/lib/extra.dart', 'int extra() => 1;\n');
      await stepWith(tdd: 'refactor');
      await commitRed();
      f.write(
        'packages/demo/lib/extra.dart',
        "import 'dart:math';\n\nint extra() => 1;\n",
      );
      final StaticVerdicts v = await verdicts();
      expect(v.outsideFiles, isEmpty);
      expect(v.problems, isEmpty, reason: '${v.problems}');
    });

    test(
      'the same import-only change is outside files under strict tdd',
      () async {
        f.write('packages/demo/lib/extra.dart', 'int extra() => 1;\n');
        await stepWith();
        await commitRed();
        f.write(
          'packages/demo/lib/extra.dart',
          "import 'dart:math';\n\nint extra() => 1;\n",
        );
        final StaticVerdicts v = await verdicts();
        expect(v.outsideFiles, <String>['M packages/demo/lib/extra.dart']);
      },
    );

    test('a clean step has no problems and reports every static key', () async {
      await stepWith();
      await commitRed();
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final StaticVerdicts v = await verdicts();
      expect(v.problems, isEmpty, reason: '${v.data}');
      expect(v.data.keys.toSet(), <String>{
        'outside_files',
        'forbidden',
        'postconditions',
        'stub_drift',
        'outside_tests',
      });
    });

    test('self hosting without a trusted config fails forbid_global', () async {
      await stepWith();
      await commitRed();
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final StaticVerdicts v = await verdicts(selfHosting: true);
      expect(v.problems, hasLength(1), reason: '${v.problems}');
      expect(v.problems.single, contains('forbid_global unreadable'));
    });
  });

  group('precheck runs the static verdicts as a gate', () {
    test('an outside lib/ file fails precheck and names it', () async {
      await stepWith();
      await commitRed();
      f.write('packages/demo/lib/extra.dart', 'int extra() => 1;\n');
      final GateResult r = await precheck(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.gate, 'precheck');
      expect(r.ok, isFalse);
      expect(r.data['outside_files'], <String>[
        'A packages/demo/lib/extra.dart',
      ]);
      expect(r.summary, contains('extra.dart'));
    });

    test('a clean change to the step file passes precheck', () async {
      await stepWith();
      await commitRed();
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final GateResult r = await precheck(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.gate, 'precheck');
      expect(r.ok, isTrue);
      expect(
        r.summary,
        'precheck: in scope, no forbidden patterns, postconditions hold, '
        'stubs and tests unchanged',
      );
    });
  });
}
