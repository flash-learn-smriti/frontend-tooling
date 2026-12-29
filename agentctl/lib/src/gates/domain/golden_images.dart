import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

final RegExp _fileName = RegExp(r'''fileName:\s*['"]([^'"]+)['"]''');

const List<String> goldenEnvironments = <String>['ci'];

bool isGoldenImage(String path) =>
    path.endsWith('.png') &&
    path.contains('/test/goldens/') &&
    !path.contains('/failures/');

Set<String> goldenImagesOf(Workspace ws, String testFile) {
  if (!ws.exists(testFile)) {
    return const <String>{};
  }
  return _goldenPaths(testFile, ws.read(testFile));
}

Set<String> _goldenPaths(String testFile, String source) {
  final String dir = p.posix.dirname(testFile);
  return <String>{
    for (final RegExpMatch m in _fileName.allMatches(source))
      for (final String env in goldenEnvironments) '$dir/$env/${m[1]}.png',
  };
}
