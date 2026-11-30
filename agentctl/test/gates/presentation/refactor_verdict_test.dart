import 'dart:convert';

import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/refactor_verdict.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

const _integration = 'packages/demo/integration_test/a_test.dart';
const _caseName = 'desktop: a fresh install lands on Welcome (A1)';

String _integrationSource({int expects = 2}) =>
    "import 'package:demo/demo.dart';\n"
    "void main() {\n  testWidgets('$_caseName', (tester) async {\n"
    '${List.filled(expects, '    expect(answer(), 0);\n').join()}'
    '  });\n}\n';

String _passing() => [
  {
    'type': 'suite',
    'suite': {'id': 0, 'path': 'test/b_test.dart'},
  },
  {
    'type': 'testStart',
    'test': {'id': 1, 'name': 'passes', 'suiteID': 0},
  },
  {'type': 'testDone', 'testID': 1, 'result': 'success'},
].map(jsonEncode).join('\n');

void main() {
  late Fixture f;
  late RecordingShell shell;
  late StepContext ctx;
  late String base;

  setUp(() async {
    f = await Fixture.create();
    f.write(_integration, _integrationSource());
    f.write(
      'packages/demo/test/b_test.dart',
      "import 'package:demo/demo.dart';\nvoid main() {}\n",
    );
    await f.git(['add', '.']);
    await f.git(['commit', '-qm', 'base']);
    base = await f.git(['rev-parse', 'HEAD']);
    shell = RecordingShell(passThrough: (exe, _) => exe == 'git')
      ..on((exe, _) => exe == 'flutter', ProcResult(0, _passing(), ''));
    final ws = Workspace(f.dir.path, shell, files: const IoFileStore());
    ctx = await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws));
  });
  tearDown(() => f.dispose());

  test('a refactor that removes an integration case reports it in lost_cases '
      '(A13)', () async {
    f.write(_integration, 'void main() {}\n');
    final v = await refactorVerdict(ctx, base, const [
      Change('M', _integration),
    ]);
    expect(v.lost, contains(_caseName));
  });

  test('a refactor that drops an assertion from an integration file reports '
      'weakened_tests (A13)', () async {
    f.write(_integration, _integrationSource(expects: 1));
    final v = await refactorVerdict(ctx, base, const [
      Change('M', _integration),
    ]);
    expect(v.lost, isEmpty);
    expect(v.weakened, hasLength(1));
    expect(v.weakened.single, contains('packages/demo'));
  });

  test('a refactor runs only test/ files for failing_cases (A13)', () async {
    f.write('packages/demo/lib/demo.dart', 'int answer() => 1;\n');
    final v = await refactorVerdict(ctx, base, const [
      Change('M', 'packages/demo/lib/demo.dart'),
    ]);
    final flutterCalls = shell.calls.where((c) => c.$1 == 'flutter').toList();
    expect(flutterCalls, isNotEmpty);
    expect(
      flutterCalls.any((c) => c.$2.any((a) => a.contains('integration_test'))),
      isFalse,
    );
    expect(v.failing, isEmpty);
  });
}
