import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

/// Test snapshot (declarations + assertion counts) of [dirs] at [rev].
Future<Map<String, Object?>> snapshotAt(
  GitRepositoryInterface git,
  String rev,
  List<String> dirs,
) async {
  final out = <String, Object?>{};
  for (final dir in dirs) {
    final names = await git.out([
      'ls-tree',
      '-r',
      '--name-only',
      rev,
      '--',
      for (final sub in testDirs) '$dir/$sub',
    ]).orThrow();
    for (final path in names.split('\n')) {
      if (!path.endsWith('.dart') || isGenerated(path)) continue;
      final src = await git.out(['show', '$rev:$path']).orThrow();
      out[path] = {
        'tests': testDeclarations(src),
        'assertions': assertionCount(src),
      };
    }
  }
  return out;
}

Map<String, Object?> snapshotNow(Workspace ws, List<String> dirs) =>
    testSnapshot(ws, dirs).map((k, v) => MapEntry(k, v));
