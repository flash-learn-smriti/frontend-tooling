import 'dart:math';

import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_rules.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

void main() {
  Workspace newWs() {
    final ws = Workspace('/w', RecordingShell(), files: MemoryFileStore());
    ws.write(
      'apps/smriti/pubspec.yaml',
      'name: smriti\nversion: 0.1.0\nenvironment:\n  flutter: ">=3.0.0"\n',
    );
    ws.write('apps/smriti/linux/CMakeLists.txt', '');
    ws.write('packages/design/pubspec.yaml', 'name: design\nversion: 0.1.0\n');
    return ws;
  }

  const stepPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

  /// The issues about [file] when a step on [pkg] lists it in `tests:`.
  List<String> fileIssues(String pkg, String file) {
    final ws = newWs();
    final source =
        '---\nid: 01-01\npackages: [$pkg]\ntdd: strict\n'
        'tests:\n  - file: $file\n    cases:\n      - "a case"\n---\n# 01-01\n';
    ws.write(stepPath, source);
    final step = Step.parse(stepPath, source);
    final plan = planOf([
      [step],
    ]);
    return stepIssues(
      ws,
      plan,
      step,
      expectedId: '01-01',
    ).where((i) => i.contains(file)).toList();
  }

  group('integration test rules', () {
    test('accepts an integration_test file on a package with a linux runner '
        '(A1)', () {
      expect(
        fileIssues(
          'smriti',
          'apps/smriti/integration_test/flows/launch_test.dart',
        ),
        isEmpty,
      );
    });

    test('rejects an integration_test file on a package without a linux '
        'runner (A2)', () {
      const file = 'packages/design/integration_test/flows/launch_test.dart';
      expect(
        fileIssues('design', file),
        orderedEquals([
          '$stepPath: test file $file needs a package with a linux/ runner',
        ]),
      );
    });

    test('rejects an integration_test file that is not *_test.dart (A2)', () {
      const file = 'apps/smriti/integration_test/flows/launch.dart';
      expect(
        fileIssues('smriti', file),
        orderedEquals(['$stepPath: test file $file is not *_test.dart']),
      );
    });

    test('still rejects a test file outside test/ and integration_test/', () {
      const file = 'apps/smriti/lib/flows/launch_test.dart';
      expect(
        fileIssues('smriti', file),
        orderedEquals([
          "$stepPath: test file $file is not under a listed package's test/",
        ]),
      );
    });

    test('isIntegrationTest holds only for *_test.dart files under an '
        'integration_test segment', () {
      expect(isIntegrationTest('integration_test/flows/b_test.dart'), isTrue);
      expect(
        isIntegrationTest('apps/smriti/integration_test/flows/b_test.dart'),
        isTrue,
      );
      expect(
        isIntegrationTest('apps/smriti/integration_test/harness/harness.dart'),
        isFalse,
      );
      expect(isIntegrationTest('apps/smriti/test/a_test.dart'), isFalse);
      expect(isIntegrationTest('my_integration_test/a_test.dart'), isFalse);

      final random = Random(7);
      const names = ['a', 'b_test.dart', 'integration_test', 'test', 'x_test'];
      for (var i = 0; i < 200; i++) {
        final segments = [
          for (var j = 0; j < 1 + random.nextInt(5); j++)
            names[random.nextInt(names.length)],
        ];
        final path = segments.join('/');
        final expected =
            path.endsWith('_test.dart') &&
            segments.take(segments.length - 1).contains('integration_test');
        expect(isIntegrationTest(path), expected, reason: path);
      }
    });
  });
}
