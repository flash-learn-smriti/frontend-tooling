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
      if (line.startsWith('SF:')) {
        final String path = line.substring(3);
        final String fixed;
        if (p.isAbsolute(path)) {
          fixed = p.isWithin(root, path)
              ? p.posix.joinAll(p.split(p.relative(path, from: root)))
              : path;
        } else {
          fixed = p.posix.normalize(p.posix.join(dir, path));
        }
        out.writeln('SF:$fixed');
      } else {
        out.writeln(line);
      }
    }
  }
  return out.toString();
}
