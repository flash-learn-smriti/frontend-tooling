import 'package:path/path.dart' as p;

/// Concatenates per-package lcov files into one whose `SF:` paths are
/// relative to [root]. [lcovByPackageDir] is keyed by repo-relative package
/// dir; packages are emitted in key order.
String mergeLcov(String root, Map<String, String> lcovByPackageDir) {
  final StringBuffer out = StringBuffer();
  for (final String dir in lcovByPackageDir.keys.toList()..sort()) {
    for (final String line in lcovByPackageDir[dir]!.split('\n')) {
      if (line.isEmpty) {
        continue;
      }
      out.writeln(_mergedLine(root, dir, line));
    }
  }
  return out.toString();
}

String _mergedLine(String root, String dir, String line) =>
    line.startsWith('SF:')
    ? 'SF:${_sourcePath(root, dir, line.substring(3))}'
    : line;

String _sourcePath(String root, String dir, String path) {
  if (!p.isAbsolute(path)) {
    return p.posix.normalize(p.posix.join(dir, path));
  }
  return _rootRelative(root, path);
}

String _rootRelative(String root, String path) => p.isWithin(root, path)
    ? p.posix.joinAll(p.split(p.relative(path, from: root)))
    : path;
