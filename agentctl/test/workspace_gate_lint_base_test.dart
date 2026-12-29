import 'package:agentctl/src/gates/presentation/workspace_gate.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '_fixture.dart';
import '_gate_workspace.dart';

class _SpyShell extends GateShell {
  _SpyShell(super.root);

  final List<(String, List<String>, Map<String, String>)> calls =
      <(String, List<String>, Map<String, String>)>[];

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) {
    calls.add((executable, args, env));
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
  late _SpyShell spy;
  late String base;

  setUp(() async {
    g = await GateWorkspace.create();
    spy = _SpyShell(g.dir.path);
    base = await g.git(<String>['rev-parse', 'HEAD']);
  });
  tearDown(() => g.dispose());

  Iterable<(String, List<String>, Map<String, String>)> justLint() =>
      spy.calls.where(
        ((String, List<String>, Map<String, String>) c) =>
            c.$1 == 'just' && c.$2.length == 1 && c.$2.first == 'lint',
      );

  test('runs just lint with LINT_BASE set to the empty string', () async {
    final Workspace ws = Workspace(g.dir.path, spy, files: const IoFileStore());
    await workspaceGate(ws, gitFor(ws), 'chain-gate', base);

    final List<(String, List<String>, Map<String, String>)> lints = justLint()
        .toList();
    expect(lints, hasLength(1));
    expect(
      lints.single.$3,
      containsPair('LINT_BASE', ''),
      reason: 'the change rules must not re-run over the whole chain',
    );
  });

  test('still runs dart format as before', () async {
    final Workspace ws = Workspace(g.dir.path, spy, files: const IoFileStore());
    await workspaceGate(ws, gitFor(ws), 'chain-gate', base);

    expect(
      spy.calls.where(
        ((String, List<String>, Map<String, String>) c) =>
            c.$1 == 'dart' && c.$2.first == 'format',
      ),
      hasLength(1),
    );
  });
}
