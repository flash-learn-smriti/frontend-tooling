import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/feature/domain/local_env.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

List<String> copyLocalEnv(Workspace from, Workspace to) {
  if (tlsDir.isEmpty || !from.exists(tlsDir)) {
    return const <String>[];
  }
  copyDir(from.files, from.abs(tlsDir), to.abs(tlsDir));
  return <String>['$tlsDir from ${from.root}'];
}

void copyDir(FileStore files, String from, String to) {
  for (final FileEntry e in files.list(from, recursive: true).orThrow()) {
    if (e.type != EntryType.file) {
      continue;
    }
    files.copy(e.path, p.join(to, p.relative(e.path, from: from))).orThrow();
  }
}
