import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/check_gate.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

const String _kTest = '''

void main() {
  test('answers 42', () {
    expect(answer(), 42);
  });
}
''';

void main() {
  late Fixture f;
  setUp(() async {
    f = await Fixture.create();
  });
  tearDown(() => f.dispose());

  Future<void> commitRed() async {
    f.write('packages/demo/test/answer_01_01_test.dart', _kTest);
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
  }

  Future<void> commitAs(String phase) async {
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '--allow-empty',
      '-m',
      '$phase\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: $phase',
    ]);
  }

  Future<StepContext> ctx() =>
      StepContext.load(f.ws, 'topic', '01-01', git: gitFor(f.ws));

  Future<void> stepWith({
    String extra = '',
    String stubs = 'int answer();',
  }) async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01', extra: extra, stubs: stubs),
    );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-qm', 'plan', '--allow-empty']);
  }

  group('the scope of a step as check judges it', () {
    test(
      'a deletes: path left in place fails check with postconditions',
      () async {
        f.write('packages/demo/lib/src/shell.dart', 'class Shell {}\n');
        await stepWith(extra: 'deletes: [lib/src/shell.dart]\n');
        await commitRed();
        f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
        expect(r.data['postconditions'], <String>[
          'deletes: lib/src/shell.dart still exists',
        ]);
      },
    );

    test('a stub turned from abstract interface class into mixin fails '
        'check with stub_drift', () async {
      await stepWith(stubs: 'abstract interface class W {}');
      f.write(
        'packages/demo/lib/demo.dart',
        'abstract interface class W {}\nint answer() => 0;\n',
      );
      await commitRed();
      f.write(
        'packages/demo/lib/demo.dart',
        'mixin W {}\nint answer() => 42;\n',
      );
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.data['stub_drift'], <String>[
        'W: declared as "abstract interface class W", now "mixin W"',
      ]);
    });

    test('a header changed in green is drift even when a later red-fix commit '
        'already holds the changed header', () async {
      await stepWith(stubs: 'abstract interface class W {}');
      f.write(
        'packages/demo/lib/demo.dart',
        'abstract interface class W {}\nint answer() => 0;\n',
      );
      await commitAs('red');
      f.write(
        'packages/demo/lib/demo.dart',
        'mixin W {}\nint answer() => 42;\n',
      );
      await commitAs('green');
      f.write(
        'packages/demo/lib/demo.dart',
        'mixin W {}\nint answer() => 42;\nint helper() => 1;\n',
      );
      await commitAs('red-fix');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.data['stub_drift'], <String>[
        'W: declared as "abstract interface class W", now "mixin W"',
      ]);
    });

    test(
      'an unchanged header is not drift across several red-fix commits',
      () async {
        await stepWith(stubs: 'abstract interface class W {}');
        f.write(
          'packages/demo/lib/demo.dart',
          'abstract interface class W {}\nint answer() => 0;\n',
        );
        await commitAs('red');
        f.write(
          'packages/demo/lib/demo.dart',
          'abstract interface class W {}\nint answer() => 42;\n',
        );
        await commitAs('red-fix');
        f.write(
          'packages/demo/lib/demo.dart',
          'abstract interface class W {}\nint answer() => 42;\nint helper() => 1;\n',
        );
        await commitAs('red-fix');
        f.write(
          'packages/demo/lib/demo.dart',
          'abstract interface class W {}\nint answer() => 42;\nint helper() => 2;\n',
        );
        await commitAs('red-fix');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.data['stub_drift'], isEmpty, reason: '${r.summary} ${r.data}');
      },
    );

    test(
      'a test file edited outside tests: fails check with outside_tests',
      () async {
        f.write('packages/demo/test/other_test.dart', 'void main() {}\n');
        await stepWith();
        await commitRed();
        f
          ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
          ..write('packages/demo/test/other_test.dart', 'void main() {\n}\n');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
        expect(r.data['outside_tests'], <String>[
          'packages/demo/test/other_test.dart',
        ]);
      },
    );

    test('a test file outside tests: that only swaps a double for the shared '
        'one is not outside_tests', () async {
      const String other = 'packages/demo/test/other_test.dart';
      f.write(
        other,
        "import 'package:mocktail/mocktail.dart';\n\n"
        'class MockFoo extends Mock implements Foo {}\n\n'
        'void main() {}\n',
      );
      await stepWith();
      await commitRed();
      f
        ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
        ..write(
          other,
          "import 'package:mocktail/mocktail.dart';\n"
          "import 'support/mock_foo.dart';\n\n"
          'void main() {}\n',
        );
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(
        r.data['outside_tests'],
        isEmpty,
        reason: '${r.summary} ${r.data}',
      );
    });

    test('check reports a case moved from a removed file into a tests: file '
        'without moves:', () async {
      const String old = 'packages/demo/test/old_test.dart';
      f.write(old, "void main() {\n  test('answers 42', () {});\n}\n");
      await stepWith(extra: 'removes:\n  files: [$old]\n');
      f.delete(old);
      await commitRed();
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      final List<Object?> outside = r.data['outside_tests']! as List<Object?>;
      expect(outside, hasLength(1), reason: '${r.summary} ${r.data}');
      expect(outside.single, contains('moved from $old'));
    });

    test('check accepts the same move when moves: lists it', () async {
      const String old = 'packages/demo/test/old_test.dart';
      f.write(old, "void main() {\n  test('answers 42', () {});\n}\n");
      await stepWith(
        extra:
            'removes:\n  files: [$old]\n'
            'moves:\n  $old: packages/demo/test/answer_01_01_test.dart\n',
      );
      f.delete(old);
      await commitRed();
      f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
      final GateResult r = await check(
        await ctx(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(
        r.data['outside_tests'],
        isEmpty,
        reason: '${r.summary} ${r.data}',
      );
    });

    test(
      'check accepts a test file the step deletes through deletes:',
      () async {
        const String old = 'packages/demo/test/old_test.dart';
        f.write(old, "void main() {\n  test('legacy', () {});\n}\n");
        await stepWith(extra: 'deletes: [$old]\n');
        f.delete(old);
        await commitRed();
        f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(
          r.data['outside_tests'],
          isEmpty,
          reason: '${r.summary} ${r.data}',
        );
      },
    );

    test(
      'check accepts a test file moved through moves: to a new path',
      () async {
        const String old = 'packages/demo/test/old_test.dart';
        const String moved = 'packages/demo/test/moved_test.dart';
        f.write(old, "void main() {\n  test('legacy', () {});\n}\n");
        await stepWith(extra: 'moves:\n  $old: $moved\n');
        f
          ..delete(old)
          ..write(moved, "void main() {\n  test('legacy', () {});\n}\n");
        await commitRed();
        f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(
          r.data['outside_tests'],
          isEmpty,
          reason: '${r.summary} ${r.data}',
        );
      },
    );

    test(
      'check still reports a test file deleted without deletes: or moves:',
      () async {
        const String old = 'packages/demo/test/old_test.dart';
        f.write(old, "void main() {\n  test('legacy', () {});\n}\n");
        await stepWith();
        f.delete(old);
        await commitRed();
        f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
        final List<Object?> outside = r.data['outside_tests']! as List<Object?>;
        expect(outside, <String>[old], reason: '${r.summary} ${r.data}');
      },
    );
  });

  group('a test file an earlier step of the same chain created', () {
    const String earlier = 'packages/demo/test/answer_01_01_test.dart';

    Future<StepContext> second() =>
        StepContext.load(f.ws, 'topic', '01-02', git: gitFor(f.ws));

    Future<void> commitSecondRed() async {
      f.write(
        'packages/demo/test/answer_01_02_test.dart',
        _kTest.replaceFirst('answers 42', 'answers again'),
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>[
        'commit',
        '-q',
        '-m',
        'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-02\nAgent-Phase: red',
      ]);
    }

    Future<void> seedEarlier() async {
      f.write(earlier, _kTest);
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-qm', 'step 01-01']);
    }

    test('may gain a case without being listed in tests:', () async {
      await seedEarlier();
      await commitSecondRed();
      f
        ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
        ..write(
          earlier,
          _kTest.replaceFirst(
            '}\n',
            "  test('answers 43', () {\n    expect(answer(), 43);\n  });\n}\n",
          ),
        );
      final GateResult r = await check(
        await second(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(
        r.data['outside_tests'],
        isEmpty,
        reason: '${r.summary} ${r.data}',
      );
    });

    test('is outside_tests once an earlier case is removed', () async {
      await seedEarlier();
      await commitSecondRed();
      f
        ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
        ..write(earlier, 'void main() {}\n');
      final GateResult r = await check(
        await second(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['outside_tests'], <String>[earlier]);
    });

    test('is outside_tests once an earlier case is renamed', () async {
      await seedEarlier();
      await commitSecondRed();
      f
        ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
        ..write(earlier, _kTest.replaceFirst('answers 42', 'answers it'));
      final GateResult r = await check(
        await second(),
        configFiles: IoConfigFiles(f.ws.files),
      );
      expect(r.data['outside_tests'], <String>[earlier]);
    });

    test(
      'a file of a later step in the chain is still outside_tests',
      () async {
        f.write('packages/demo/test/answer_01_02_test.dart', _kTest);
        await f.git(<String>['add', '.']);
        await f.git(<String>['commit', '-qm', 'step 01-02']);
        await commitRed();
        f
          ..write('packages/demo/lib/demo.dart', 'int answer() => 42;\n')
          ..write(
            'packages/demo/test/answer_01_02_test.dart',
            '$_kTest\n// more\n',
          );
        final GateResult r = await check(
          await ctx(),
          configFiles: IoConfigFiles(f.ws.files),
        );
        expect(r.data['outside_tests'], <String>[
          'packages/demo/test/answer_01_02_test.dart',
        ]);
      },
    );
  });
}
