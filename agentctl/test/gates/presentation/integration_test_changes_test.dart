import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
import 'package:agentctl/src/gates/presentation/red_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_display.dart';
import '../../support/flutter_shell.dart';

const String _kSuite = 'packages/demo/integration_test/a_test.dart';
const String _kIntegrationHelper =
    'packages/demo/integration_test/harness/harness.dart';
const String _kTestHelper = 'packages/demo/test/harness/fake_backend.dart';
const String _kCaseName = 'desktop: a fresh install lands on Welcome (A8)';

// lint-allow: smriti/test-mirror — integration_test changes across red and green gates
void main() {
  late Fixture f;
  setUp(() async {
    f = (await Fixture.create())
      ..write(_kSuite, 'void main() {}\n')
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'tdd': 'characterize',
            'stubs': '',
            'tests': '\n  - file: $_kSuite\n    cases: ["$_kCaseName"]',
          },
        ),
      );
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-qm', 'plan']);
  });
  tearDown(() => f.dispose());

  Workspace workspace() => Workspace(
    f.dir.path,
    FlutterShell(<String>[
      _kCaseName,
    ], suitePath: 'integration_test/a_test.dart'),
    files: const IoFileStore(),
    devices: const DeviceRuns(display: FakeDisplay.new),
  );

  Future<GateResult> runRed() async {
    final Workspace ws = workspace();
    return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
  }

  void addHelpers() {
    f
      ..write(_kIntegrationHelper, 'void harness() {}\n')
      ..write(_kTestHelper, 'void fake() {}\n');
  }

  test('Change.isTest holds for files under integration_test (A8)', () {
    expect(const Change('A', _kIntegrationHelper).isTest, isTrue);
    expect(const Change('A', 'integration_test/a_test.dart').isTest, isTrue);
    expect(const Change('A', _kTestHelper).isTest, isTrue);
    expect(const Change('M', 'packages/demo/lib/demo.dart').isTest, isFalse);
  });

  test('a characterize step that added integration_test and test/harness '
      'helpers passes red (A8)', () async {
    addHelpers();
    final GateResult r = await runRed();
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(r.data['lib_changes'], isEmpty);
  });

  test('a characterize step that also changed lib/main.dart fails with '
      'lib file(s) changed (A8)', () async {
    addHelpers();
    f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
    final GateResult r = await runRed();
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
    f
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'stubs': '',
            'tests': '\n  - file: $_kSuite\n    cases: ["$_kCaseName"]',
            'verify': '["true"]',
          },
        ),
      )
      ..write(_kIntegrationHelper, 'void harness() {}\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-qm',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
    f.write(_kIntegrationHelper, 'void harness() { /* edited */ }\n');
    final Workspace ws = workspace();
    final GateResult r = await green(
      await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
      configFiles: IoConfigFiles(ws.files),
    );
    expect(r.data['test_edits'], <String>['M $_kIntegrationHelper']);
  });
}
