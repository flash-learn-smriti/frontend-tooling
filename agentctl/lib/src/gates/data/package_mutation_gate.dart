import 'package:agentctl/src/gates/data/hunk_reverter.dart';
import 'package:agentctl/src/gates/data/step_test_runner.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/tree_copier.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

class PackageHunkReverter implements HunkReverter {
  PackageHunkReverter({
    required this.ws,
    required this.copier,
    required this.files,
  });

  final Workspace ws;
  final TreeCopier copier;
  final FileStore files;

  @override
  Future<ScratchTree> revert(MutationHunk hunk) => ScratchHunkReverter(
    root: ws.root,
    package: hunk.file.split('/').take(2).join('/'),
    copier: copier,
    files: files,
  ).revert(hunk);
}

@module
abstract class MutationGateModule {
  @LazySingleton(scope: 'run')
  MutationGate gate(Workspace ws, TreeCopier copier, FileStore files) =>
      MutationGate(
        reverter: PackageHunkReverter(ws: ws, copier: copier, files: files),
        runner: WorkspaceStepTestRunner(ws: ws),
      );
}
