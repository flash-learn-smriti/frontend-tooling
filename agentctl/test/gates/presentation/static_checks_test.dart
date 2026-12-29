import 'package:agentctl/src/gates/presentation/static_checks.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../_gate_workspace.dart';

/// A shell whose `just lint` fails; every other command is the fake shell's.
class _LintFailShell extends GateShell {
  _LintFailShell(super.root);

  final List<Map<String, String>> lintEnvs = <Map<String, String>>[];

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) {
    if (executable == 'just' && args.single == 'lint') {
      lintEnvs.add(env);
      return Future<ProcResult>.value(
        const ProcResult(1, 'lib/a.dart: unused import', ''),
      );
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
  late GateWorkspace g;
  late String base;

  setUp(() async {
    g = await GateWorkspace.create();
    base = await g.git(<String>['rev-parse', 'HEAD']);
  });
  tearDown(() => g.dispose());

  test('a green workspace passes lint, format and docs, each reported as a '
      'check', () async {
    final StaticChecks s = await runStaticChecks(g.ws, gitFor(g.ws), base);

    expect(s.checks, <String, bool>{
      'lint': true,
      'format': true,
      'docs': true,
    });
    expect(s.details, isEmpty);
  });

  test('lint runs once with LINT_BASE set to the empty string, so the change '
      'rules do not re-run over the whole chain', () async {
    final _LintFailShell shell = _LintFailShell(g.dir.path);
    final Workspace ws = Workspace(
      g.dir.path,
      shell,
      files: const IoFileStore(),
    );

    await runStaticChecks(ws, gitFor(ws), base);

    expect(shell.lintEnvs, hasLength(1));
    expect(shell.lintEnvs.single, containsPair('LINT_BASE', ''));
  });

  test('a failing lint is a false check whose output is in details, and '
      'format and docs still run', () async {
    final _LintFailShell shell = _LintFailShell(g.dir.path);
    final Workspace ws = Workspace(
      g.dir.path,
      shell,
      files: const IoFileStore(),
    );

    final StaticChecks s = await runStaticChecks(ws, gitFor(ws), base);

    expect(s.checks.keys, containsAll(<String>['lint', 'format', 'docs']));
    expect(s.checks['lint'], isFalse);
    expect(s.details['lint'], contains('unused import'));
    expect(s.checks.containsKey('test'), isFalse);
  });
}
