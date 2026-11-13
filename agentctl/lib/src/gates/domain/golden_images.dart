import 'package:path/path.dart' as p;

import '../../workspace/domain/workspace.dart';

final _fileName = RegExp(r'''fileName:\s*['"]([^'"]+)['"]''');

/// Environments alchemist renders a golden in, as `goldenFilePath` in
/// `test_support` names their directories.
const goldenEnvironments = ['linux', 'ci'];

/// A committed golden PNG — not a diff image alchemist leaves in `failures/`
/// (git-ignored) next to a failing golden.
bool isGoldenImage(String path) =>
    path.endsWith('.png') &&
    path.contains('/test/goldens/') &&
    !path.contains('/failures/');

/// The PNGs the golden test at [testFile] owns: every `fileName:` it passes
/// to `goldenTest`, in each environment, next to the test file.
Set<String> goldenImagesOf(Workspace ws, String testFile) {
  if (!ws.exists(testFile)) return const {};
  final dir = p.posix.dirname(testFile);
  return {
    for (final m in _fileName.allMatches(ws.read(testFile)))
      for (final env in goldenEnvironments) '$dir/$env/${m[1]}.png',
  };
}
