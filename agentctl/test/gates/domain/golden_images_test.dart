import 'package:agentctl/src/gates/domain/golden_images.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

const String _testFile = 'packages/x/test/hello_test.dart';

Workspace _ws(Map<String, String> files) => Workspace(
  '/w',
  RecordingShell(),
  files: MemoryFileStore(
    files: <String, String>{
      for (final MapEntry<String, String> e in files.entries)
        '/w/${e.key}': e.value,
    },
  ),
);

void main() {
  test('each golden file name expands to every golden environment', () {
    final Set<String> images = goldenImagesOf(
      _ws(<String, String>{
        _testFile: '''
await expectLater(find.byType(A), matchesGoldenFile(fileName: 'hello'));
await expectLater(find.byType(B), matchesGoldenFile(fileName: "world"));
''',
      }),
      _testFile,
    );

    expect(images, <String>{
      for (final String env in goldenEnvironments)
        'packages/x/test/$env/hello.png',
      for (final String env in goldenEnvironments)
        'packages/x/test/$env/world.png',
    });
  });

  test('a test file with no golden matches yields nothing', () {
    expect(
      goldenImagesOf(
        _ws(<String, String>{_testFile: 'void main() {}'}),
        _testFile,
      ),
      isEmpty,
    );
  });

  test('a missing test file yields nothing', () {
    expect(goldenImagesOf(_ws(<String, String>{}), _testFile), isEmpty);
  });

  test('isGoldenImage skips failure output', () {
    expect(isGoldenImage('packages/x/test/goldens/a.png'), isTrue);
    expect(isGoldenImage('packages/x/test/goldens/failures/a.png'), isFalse);
  });
}
