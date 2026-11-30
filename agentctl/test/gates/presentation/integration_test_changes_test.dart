import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
import 'package:agentctl/src/gates/presentation/red_gate.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_display.dart';
import '../../support/flutter_shell.dart';

const _suite = 'packages/demo/integration_test/a_test.dart';
const _integrationHelper =
    'packages/demo/integration_test/harness/harness.dart';
const _testHelper = 'packages/demo/test/harness/fake_backend.dart';
const _caseName = 'desktop: a fresh install lands on Welcome (A8)';

void main() {
  late Fixture f;
  setUp(() async {
    f = await Fixture.create();
    f.write(_suite, 'void main() {}\n');
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile2(
        fields: {
          'tdd': 'characterize',
          'stubs': '',
          'tests': '\n  - file: $_suite\n    cases: ["$_caseName"]',
        },
      ),
    );
    await f.git(['add', '.']);
    await f.git(['commit', '-qm', 'plan']);
  });
  tearDown(() => f.dispose());

  Workspace workspace() => Workspace(
    f.dir.path,
    FlutterShell([_caseName], suitePath: 'integration_test/a_test.dart'),
    files: const IoFileStore(),
    devices: DeviceRuns(display: () => FakeDisplay()),
  );

  Future<GateResult> runRed() async {
    final ws = workspace();
    return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
  }

  void addHelpers() {
    f.write(_integrationHelper, 'void harness() {}\n');
    f.write(_testHelper, 'void fake() {}\n');
  }

  test('Change.isTest holds for files under integration_test (A8)', () {
    expect(Change('A', _integrationHelper).isTest, isTrue);
    expect(Change('A', 'integration_test/a_test.dart').isTest, isTrue);
    expect(Change('A', _testHelper).isTest, isTrue);
    expect(Change('M', 'packages/demo/lib/demo.dart').isTest, isFalse);
  });

  test('a characterize step that added integration_test and test/harness '
      'helpers passes red (A8)', () async {
    addHelpers();
    final r = await runRed();
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(r.data['lib_changes'], isEmpty);
  });

  test('a characterize step that also changed lib/main.dart fails with '
      'lib file(s) changed (A8)', () async {
    addHelpers();
    f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    final r = await runRed();
    expect(r.ok, isFalse);
    expect(
      r.summary,
      contains(
        'characterize: lib file(s) changed: packages/demo/lib/demo.dart',
      ),
    );
  });

  test('green reports an implementer edit to an integration_test helper as '
      'a test change (A10)', () async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile2(
        fields: {
          'stubs': '',
          'tests': '\n  - file: $_suite\n    cases: ["$_caseName"]',
          'verify': '["true"]',
        },
      ),
    );
    f.write(_integrationHelper, 'void harness() {}\n');
    await f.git(['add', '.']);
    await f.git([
      'commit',
      '-qm',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\n'
          'Agent-Step: 01-01\nAgent-Phase: red',
    ]);
    f.write(_integrationHelper, 'void harness() { /* edited */ }\n');
    final ws = workspace();
    final r = await green(
      await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
    );
    expect(r.data['test_edits'], ['M $_integrationHelper']);
  });
}
