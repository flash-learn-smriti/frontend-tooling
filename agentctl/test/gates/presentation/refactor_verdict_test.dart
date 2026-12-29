import 'dart:convert';

import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/refactor_verdict.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

const String _kIntegration = 'packages/demo/integration_test/a_test.dart';
const String _kCaseName = 'desktop: a fresh install lands on Welcome (A1)';

String _integrationSource({int expects = 2}) =>
    "import 'package:demo/demo.dart';\n"
    "void main() {\n  testWidgets('$_kCaseName', (tester) async {\n"
    '${List<String>.filled(expects, '    expect(answer(), 0);\n').join()}'
    '  });\n}\n';

String _passing() => <Map<String, Object>>[
  <String, Object>{
    'type': 'suite',
    'suite': <String, Object>{'id': 0, 'path': 'test/b_test.dart'},
  },
  <String, Object>{
    'type': 'testStart',
    'test': <String, Object>{'id': 1, 'name': 'passes', 'suiteID': 0},
  },
  <String, Object>{'type': 'testDone', 'testID': 1, 'result': 'success'},
].map(jsonEncode).join('\n');

void main() {
  late Fixture f;
  late RecordingShell shell;
  late StepContext ctx;
  late String base;

  setUp(() async {
    f = (await Fixture.create())
      ..write(_kIntegration, _integrationSource())
      ..write(
        'packages/demo/test/b_test.dart',
        "import 'package:demo/demo.dart';\nvoid main() {}\n",
      );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-qm', 'base']);
    base = await f.git(<String>['rev-parse', 'HEAD']);
    shell = RecordingShell(passThrough: (String exe, _) => exe == 'git')
      ..on((String exe, _) => exe == 'flutter', ProcResult(0, _passing(), ''));
    final Workspace ws = Workspace(
      f.dir.path,
      shell,
      files: const IoFileStore(),
    );
    ctx = await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws));
  });
  tearDown(() => f.dispose());

  test('a refactor that removes an integration case reports it in lost_cases '
      '(A13)', () async {
    f.write(_kIntegration, 'void main() {}\n');
    final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
      Change('M', _kIntegration),
    ]);
    expect(v.lost, contains(_kCaseName));
  });

  test('a refactor that drops an assertion from an integration file reports '
      'weakened_tests (A13)', () async {
    f.write(_kIntegration, _integrationSource(expects: 1));
    final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
      Change('M', _kIntegration),
    ]);
    expect(v.lost, isEmpty);
    expect(v.weakened, hasLength(1));
    expect(v.weakened.single, contains('packages/demo'));
  });

  test('a refactor runs only test/ files for failing_cases (A13)', () async {
    f.write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
    final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
      Change('M', 'packages/demo/lib/demo.dart'),
    ]);
    final List<(String, List<dynamic>)> flutterCalls = shell.calls
        .where(((String, List<dynamic>) c) => c.$1 == 'flutter')
        .toList();
    expect(flutterCalls, isNotEmpty);
    expect(
      flutterCalls.any(
        ((String, List<dynamic>) c) => c.$2.whereType<String>().any(
          (String a) => a.contains('integration_test'),
        ),
      ),
      isFalse,
    );
    expect(v.failing, isEmpty);
  });

  test('a refactor that changes nothing has no lost, weakened or failing '
      'tests (A13)', () async {
    final RefactorVerdict v = await refactorVerdict(
      ctx,
      base,
      const <Change>[],
    );
    expect(v.lost, isEmpty);
    expect(v.weakened, isEmpty);
    expect(v.failing, isEmpty);
  });

  test(
    'weakened_tests names the package and both assertion counts (A13)',
    () async {
      f.write(_kIntegration, _integrationSource(expects: 1));
      final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
        Change('M', _kIntegration),
      ]);
      expect(v.weakened, <String>['packages/demo: 2 assertions before, 1 now']);
    },
  );

  test('a failing test is reported as file: name (A13)', () async {
    shell.on(
      (String exe, _) => exe == 'flutter',
      ProcResult(0, _failing(), ''),
    );
    f.write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
    final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
      Change('M', 'packages/demo/lib/demo.dart'),
    ]);
    expect(v.failing, <String>['test/b_test.dart: breaks']);
  });

  test('a test file that fails to load is reported in failing (A13)', () async {
    shell.on(
      (String exe, _) => exe == 'flutter',
      ProcResult(1, _loadFailing(), ''),
    );
    f.write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
    final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
      Change('M', 'packages/demo/lib/demo.dart'),
    ]);
    expect(v.failing, <String>['loading test/b_test.dart: Error: boom']);
  });

  test('a changed lib file reached only through an export selects the tests '
      'that import the exporting file (A13)', () async {
    f
      ..write('packages/demo/lib/demo.dart', "export 'src/core.dart';\n")
      ..write('packages/demo/lib/src/core.dart', 'int answer() => 0;\n');
    final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
      Change('M', 'packages/demo/lib/src/core.dart'),
    ]);
    final List<(String, List<dynamic>)> flutterCalls = _flutterCalls(shell);
    expect(flutterCalls, hasLength(1));
    expect(_dartArgs(flutterCalls.single.$2), <String>['test/b_test.dart']);
    expect(v.failing, isEmpty);
  });

  test('a changed non-Dart file in lib selects no tests (A13)', () async {
    f
      ..write(
        'packages/demo/test/data_import_test.dart',
        "import '../lib/data.json';\nvoid main() {}\n",
      )
      ..write('packages/demo/lib/data.json', '{}\n');
    final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
      Change('M', 'packages/demo/lib/data.json'),
    ]);
    expect(_flutterCalls(shell), isEmpty);
    expect(v.failing, isEmpty);
  });

  test('a package with no test to run starts no test run (A13)', () async {
    f.write('packages/demo/lib/unused.dart', 'int unused() => 0;\n');
    final RefactorVerdict v = await refactorVerdict(ctx, base, const <Change>[
      Change('M', 'packages/demo/lib/unused.dart'),
    ]);
    expect(_flutterCalls(shell), isEmpty);
    expect(v.failing, isEmpty);
  });
}

List<(String, List<dynamic>)> _flutterCalls(RecordingShell shell) => shell.calls
    .where(((String, List<dynamic>) c) => c.$1 == 'flutter')
    .toList();

List<String> _dartArgs(List<dynamic> args) =>
    args.whereType<String>().where((String a) => a.endsWith('.dart')).toList();

String _loadFailing() => <Map<String, Object>>[
  <String, Object>{
    'type': 'testStart',
    'test': <String, Object>{
      'id': 1,
      'name': 'loading test/b_test.dart',
      'suiteID': 0,
    },
  },
  <String, Object>{'type': 'error', 'testID': 1, 'error': 'Error: boom'},
  <String, Object>{'type': 'testDone', 'testID': 1, 'result': 'error'},
].map(jsonEncode).join('\n');

String _failing() => <Map<String, Object>>[
  <String, Object>{
    'type': 'suite',
    'suite': <String, Object>{'id': 0, 'path': 'test/b_test.dart'},
  },
  <String, Object>{
    'type': 'testStart',
    'test': <String, Object>{'id': 1, 'name': 'breaks', 'suiteID': 0},
  },
  <String, Object>{'type': 'testDone', 'testID': 1, 'result': 'failure'},
].map(jsonEncode).join('\n');
