import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

(Workspace, RecordingShell) _workspace() {
  final RecordingShell shell = RecordingShell();
  final MemoryFileStore files = MemoryFileStore(
    files: <String, String>{
      '/w/apps/demo/pubspec.yaml':
          'name: demo\ndev_dependencies:\n  flutter_test:\n    sdk: flutter\n',
      '/w/apps/demo/test/a_test.dart': '',
      '/w/apps/demo/integration_test/b_test.dart': '',
    },
  );
  return (Workspace('/w', shell, files: files), shell);
}

void _expectTestDirsOnly(RecordingShell shell) {
  final List<(String, List<dynamic>)> flutterCalls = shell.calls
      .where(((String, List<dynamic>) c) => c.$1 == 'flutter')
      .toList();
  expect(flutterCalls, isNotEmpty);
  for (final (_, List<dynamic> dynArgs) in flutterCalls) {
    final List<String> args = dynArgs.cast<String>();
    expect(args.first, 'test');
    expect(args.where((String a) => a.contains('integration_test')), isEmpty);
    expect(args, isNot(contains('-d')));
  }
}

void main() {
  group('workspace test dirs', () {
    test('runPackageTests names no file, so integration_test stays out of the '
        'workspace gate (A18)', () async {
      final (Workspace ws, RecordingShell shell) = _workspace();
      await runPackageTests(ws, 'apps/demo');
      _expectTestDirsOnly(shell);
      expect(
        shell.calls.single.$2.cast<String>().where(
          (String a) => a.endsWith('.dart'),
        ),
        isEmpty,
      );
    });

    test('runPackageTests with coverage names no integration_test path '
        '(A18)', () async {
      final (Workspace ws, RecordingShell shell) = _workspace();
      await runPackageTests(ws, 'apps/demo', coverage: true);
      _expectTestDirsOnly(shell);
      expect(shell.calls.single.$2, contains('--coverage'));
    });
  });
}
