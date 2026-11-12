import 'package:path/path.dart' as p;

/// Concatenates per-package lcov files into one whose `SF:` paths are
/// relative to [root]. [lcovByPackageDir] is keyed by repo-relative package
/// dir; packages are emitted in key order.
String mergeLcov(String root, Map<String, String> lcovByPackageDir) {
  final out = StringBuffer();
  for (final dir in lcovByPackageDir.keys.toList()..sort()) {
    for (final line in lcovByPackageDir[dir]!.split('\n')) {
      if (line.isEmpty) continue;
      if (line.startsWith('SF:')) {
        final path = line.substring(3);
        final String fixed;
        if (p.isAbsolute(path)) {
          fixed = p.isWithin(root, path) ? p.relative(path, from: root) : path;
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
