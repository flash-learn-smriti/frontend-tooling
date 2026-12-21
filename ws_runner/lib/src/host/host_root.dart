import 'dart:io';

import 'package:path/path.dart' as p;

/// The environment variable that overrides the host root.
const String hostRootEnvironment = 'WS_ROOT';

/// The directory `ws` runs against: [override] (`--root`), else
/// `$WS_ROOT`, else the git toplevel of [cwd], else [cwd] itself. Never the
/// directory ws_runner's own sources live in.
String resolveHostRoot({
  String? override,
  Map<String, String>? environment,
  String? cwd,
}) {
  final String start = cwd ?? Directory.current.path;
  final String? explicit =
      override ?? (environment ?? Platform.environment)[hostRootEnvironment];
  if (explicit != null && explicit.isNotEmpty) {
    return p.normalize(p.absolute(start, explicit));
  }
  for (Directory dir = Directory(start).absolute; ; dir = dir.parent) {
    if (FileSystemEntity.typeSync(p.join(dir.path, '.git')) !=
        FileSystemEntityType.notFound) {
      return dir.path;
    }
    if (dir.parent.path == dir.path) {
      return p.normalize(p.absolute(start));
    }
  }
}
