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

class _ChangeLintShell implements Shell {
  _ChangeLintShell(this.outcome);

  ProcResult outcome;
  final List<List<String>> lintCalls = <List<String>>[];
  final List<String?> lintCwds = <String?>[];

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
        args.length > 2 &&
        args[0] == 'run' &&
        args[1] == 'tool/ws_runner/bin/ws.dart') {
      lintCalls.add(args);
      lintCwds.add(cwd);
      return Future<ProcResult>.value(outcome);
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

void main() {
  late Fixture f;
  late _ChangeLintShell shell;
  late Workspace ws;

  setUp(() async {
    f = await Fixture.create();
    shell = _ChangeLintShell(const ProcResult(0, '', ''));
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

  Future<StepContext> ctx() =>
      StepContext.load(ws, 'topic', '01-01', git: gitFor(ws));

  Future<GateResult> runCheck(StepContext c) =>
      check(c, configFiles: IoConfigFiles(ws.files));

  test('runs the change lint once, changes-only, against the step base and '
      'the step file', () async {
    final StepContext c = await ctx();
    final String base = await c.base();
    final GateResult r = await runCheck(c);

    expect(shell.lintCalls, hasLength(1));
    expect(shell.lintCalls.single, <String>[
      'run',
      'tool/ws_runner/bin/ws.dart',
      'lint',
      '--changes-only',
      '--base',
      base,
      '--step',
      c.step.path,
    ]);
    expect(r.ok, isTrue, reason: '${r.summary} ${r.details}');
  });

  test('a zero exit adds no problem and no change_lint detail', () async {
    final GateResult r = await runCheck(await ctx());

    expect(r.ok, isTrue);
    expect(r.details.containsKey('change_lint'), isFalse);
    expect(r.summary, isNot(contains('change lint')));
  });

  test(
    'a non-zero exit fails the gate with the tool output in details',
    () async {
      shell.outcome = const ProcResult(
        1,
        'packages/demo/test/answer_01_01_test.dart:5: smriti/deleted-tests: '
            'test "answers 42" was deleted\n',
        'boom on stderr\n',
      );
      final GateResult r = await runCheck(await ctx());

      expect(r.ok, isFalse);
      expect(r.summary, contains('change lint'));
      final String detail = '${r.details['change_lint']}';
      expect(detail, contains('smriti/deleted-tests'));
      expect(detail, contains('test "answers 42" was deleted'));
      expect(detail, contains('boom on stderr'));
    },
  );

  test('a failing change lint is reported with the other problems', () async {
    shell.outcome = const ProcResult(1, 'a violation\n', '');
    f.write('apps/smriti/lib/x.dart', 'void x() {}\n');
    final GateResult r = await runCheck(await ctx());

    expect(r.ok, isFalse);
    expect(r.summary, contains('change lint'));
    expect(r.summary, contains('changes outside'));
  });

  test('runs from the workspace root', () async {
    await runCheck(await ctx());

    expect(shell.lintCwds.single, anyOf(isNull, equals(ws.root)));
  });
}
