import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/red_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/flutter_shell.dart';

const String _kTest = 'packages/demo/test/answer_01_01_test.dart';
const String _kShared = 'packages/demo/test/support/mocks.dart';

const ProcResult _kDuplicate = ProcResult(
  1,
  '1 custom lint violation(s); fix each as its guide says:\n'
      '- $_kTest:3 smriti/duplicate-test-double: `_MockAppNotifier` '
      'redeclares `MockAppNotifier` from $_kShared; import it instead '
      '(docs/guides/testing.md#Lint rules)',
  '',
);

class _LintShell extends FlutterShell {
  _LintShell(this.lint) : super(<String>['answers 42'], failing: true);

  final ProcResult lint;
  final List<List<String>> wsCalls = <List<String>>[];

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) async {
    if (executable == 'dart' && args.contains('tool/ws_runner/bin/ws.dart')) {
      wsCalls.add(args);
      return lint;
    }
    return super.runWithEnv(
      executable,
      args,
      cwd: cwd,
      env: env,
      timeout: timeout,
      settle: settle,
    );
  }
}

void main() {
  late Fixture f;
  setUp(() async {
    f = (await Fixture.create())
      ..write(_kTest, 'void main() {}\n')
      ..write(
        'packages/demo/lib/demo.dart',
        "int answer() => throw UnimplementedError('tdd-stub');\n",
      );
  });
  tearDown(() => f.dispose());

  Future<GateResult> run(_LintShell shell) async {
    final Workspace ws = Workspace(
      f.dir.path,
      shell,
      files: const IoFileStore(),
    );
    return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
  }

  test('a duplicate test double fails red and names the shared one', () async {
    final GateResult r = await run(_LintShell(_kDuplicate));
    expect(r.ok, isFalse);
    expect(r.summary, contains('MockAppNotifier'));
    expect(r.summary, contains(_kShared));
    expect(r.data['duplicate_doubles'], hasLength(1));
  });

  test('the touched test files are linted', () async {
    final _LintShell shell = _LintShell(_kDuplicate);
    await run(shell);
    expect(shell.wsCalls, <List<String>>[
      <String>['run', 'tool/ws_runner/bin/ws.dart', 'lint', '--file', _kTest],
    ]);
  });

  test('a violation of another rule leaves red ok', () async {
    final GateResult r = await run(
      _LintShell(
        const ProcResult(
          1,
          '1 custom lint violation(s); fix each as its guide says:\n'
              '- $_kTest:1 smriti/comments: prose comment',
          '',
        ),
      ),
    );
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(r.data['duplicate_doubles'], isEmpty);
  });

  test('a clean lint run leaves red ok', () async {
    final GateResult r = await run(_LintShell(const ProcResult(0, '', '')));
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(r.data['duplicate_doubles'], isEmpty);
  });

  test('a lint run that fails without violations fails red', () async {
    final GateResult r = await run(
      _LintShell(const ProcResult(64, '', 'boom')),
    );
    expect(r.ok, isFalse);
    expect(r.summary, contains('ws lint failed'));
  });
}
