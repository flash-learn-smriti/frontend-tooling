import 'dart:io';

import 'package:agentctl/src/commands/orchestrator_gates.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:test/test.dart';

import '_recording_shell.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('workspace_gate'));
  tearDown(() => dir.deleteSync(recursive: true));

  test(
    'runs just test with CI=false so the Linux goldens are checked',
    () async {
      final shell = RecordingShell();
      await workspaceGate(Workspace(dir.path, shell), 'chain-gate', 'base');

      final i = shell.calls.indexWhere(
        (c) => c.$1 == 'just' && c.$2.single == 'test',
      );
      expect(i, isNot(-1));
      expect(shell.envs[i], {'CI': 'false'});
    },
  );
}
