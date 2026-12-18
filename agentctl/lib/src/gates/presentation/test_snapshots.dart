import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/presentation/polish_gate.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

Future<Map<String, Object?>> snapshotAt(
  GitRepositoryInterface git,
  String rev,
  List<String> dirs,
) async {
  final Map<String, Object?> out = <String, Object?>{};
  for (final String dir in dirs) {
    final String names = await git.out(<String>[
      'ls-tree',
      '-r',
      '--name-only',
      rev,
      '--',
      for (final String sub in testDirs) '$dir/$sub',
    ]).orThrow();
    for (final String path in names.split('\n')) {
      if (!path.endsWith('.dart') || isGenerated(path)) {
        continue;
      }
      final String src = await git.out(<String>[
        'show',
        '$rev:$path',
      ]).orThrow();
      out[path] = <String, Object>{
        'tests': testDeclarations(src),
        'assertions': assertionCount(src),
      };
    }
  }
  return out;
}

Map<String, Object?> snapshotNow(Workspace ws, List<String> dirs) =>
    testSnapshot(ws, dirs).map(MapEntry.new);
