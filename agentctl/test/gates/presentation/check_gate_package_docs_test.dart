import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/check_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

class _DocsLintShell implements Shell {
  ProcResult docsOutcome = const ProcResult(0, '', '');
  final List<List<String>> docsCalls = <List<String>>[];
  final List<List<String>> changeCalls = <List<String>>[];

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) {
    if (executable == 'dart' &&
        args.length > 3 &&
        args[0] == 'run' &&
        args[1] == 'tool/ws_runner/bin/ws.dart' &&
        args[2] == 'lint') {
      if (args.contains('--file')) {
        docsCalls.add(args);
        return Future<ProcResult>.value(docsOutcome);
      }
      changeCalls.add(args);
      return Future<ProcResult>.value(const ProcResult(0, '', ''));
    }
    return const IoShell().runWithEnv(executable, args, cwd: cwd, env: env);
  }
}

const String _kTest = '''

void main() {
  test('answers 42', () {
    expect(answer(), 42);
  });
}
''';

List<String> _filesOf(List<String> args) => <String>[
  for (int i = 0; i < args.length - 1; i++)
    if (args[i] == '--file') args[i + 1],
];

void main() {
  late Fixture f;
  late _DocsLintShell shell;
  late Workspace ws;

  setUp(() async {
    f = await Fixture.create();
    shell = _DocsLintShell();
    ws = Workspace(f.dir.path, shell, files: const IoFileStore());
    f.write('packages/demo/test/answer_01_01_test.dart', _kTest);
    await f.git(<String>['add', '.']);
    await f.git(<String>[
      'commit',
      '-q',
      '-m',
      'red\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: red',
    ]);
    f.write('packages/demo/lib/demo.dart', 'int answer() => 42;\n');
  });
  tearDown(() => f.dispose());

  Future<GateResult> runCheck() async {
    final StepContext c = await StepContext.load(
      ws,
      'topic',
      '01-01',
      git: gitFor(ws),
    );
    return check(c, configFiles: IoConfigFiles(ws.files));
  }

  test('lints the step package AGENTS.md and README.md that exist', () async {
    f
      ..write('packages/demo/AGENTS.md', '# demo\n')
      ..write('packages/demo/README.md', '# demo\n');
    final GateResult r = await runCheck();

    expect(shell.docsCalls, hasLength(1));
    expect(_filesOf(shell.docsCalls.single), <String>[
      'packages/demo/AGENTS.md',
      'packages/demo/README.md',
    ]);
    expect(r.ok, isTrue, reason: '${r.summary} ${r.details}');
  });

  test('a package with only an AGENTS.md lints just that file', () async {
    f.write('packages/demo/AGENTS.md', '# demo\n');
    await runCheck();

    expect(_filesOf(shell.docsCalls.single), <String>[
      'packages/demo/AGENTS.md',
    ]);
  });

  test('a package with neither doc runs no docs lint', () async {
    final GateResult r = await runCheck();

    expect(shell.docsCalls, isEmpty);
    expect(shell.changeCalls, hasLength(1));
    expect(r.ok, isTrue, reason: '${r.summary} ${r.details}');
  });

  test('a docs lint failure fails the gate with its output in details', () async {
    f.write('packages/demo/AGENTS.md', '# demo\n');
    shell.docsOutcome = const ProcResult(
      1,
      'packages/demo/AGENTS.md:3: smriti/agents-symbols: `Gone` is not found\n',
      '',
    );
    final GateResult r = await runCheck();

    expect(r.ok, isFalse);
    expect(r.summary, contains('package docs lint'));
    expect(r.summary, isNot(contains('change lint')));
    expect(
      '${r.details['package_docs_lint']}',
      contains('smriti/agents-symbols'),
    );
    expect(
      '${r.details['package_docs_lint']}',
      contains('`Gone` is not found'),
    );
  });

  test('a clean docs lint adds no problem and no detail', () async {
    f.write('packages/demo/README.md', '# demo\n');
    final GateResult r = await runCheck();

    expect(r.ok, isTrue);
    expect(r.details.containsKey('package_docs_lint'), isFalse);
    expect(r.summary, isNot(contains('package docs lint')));
  });
}
