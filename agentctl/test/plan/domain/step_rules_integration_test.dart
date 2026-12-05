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
    final Workspace
    ws = Workspace('/w', RecordingShell(), files: MemoryFileStore())
      ..write(
        'apps/smriti/pubspec.yaml',
        'name: smriti\nversion: 0.1.0\nenvironment:\n  flutter: ">=3.0.0"\n',
      )
      ..write('apps/smriti/linux/CMakeLists.txt', '')
      ..write('packages/design/pubspec.yaml', 'name: design\nversion: 0.1.0\n');
    return ws;
  }

  const String stepPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

  List<String> fileIssues(String pkg, String file) {
    final Workspace ws = newWs();
    final String source =
        '---\nid: 01-01\npackages: [$pkg]\ntdd: strict\n'
        'tests:\n  - file: $file\n    cases:\n      - "a case"\n---\n# 01-01\n';
    ws.write(stepPath, source);
    final Step step = Step.parse(stepPath, source);
    final Plan plan = planOf(<List<Step>>[
      <Step>[step],
    ]);
    return stepIssues(
      ws,
      plan,
      step,
      expectedId: '01-01',
    ).where((String i) => i.contains(file)).toList();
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
      const String file =
          'packages/design/integration_test/flows/launch_test.dart';
      expect(
        fileIssues('design', file),
        orderedEquals(<dynamic>[
          '$stepPath: test file $file needs a package with a linux/ runner',
        ]),
      );
    });

    test('rejects an integration_test file that is not *_test.dart (A2)', () {
      const String file = 'apps/smriti/integration_test/flows/launch.dart';
      expect(
        fileIssues('smriti', file),
        orderedEquals(<dynamic>[
          '$stepPath: test file $file is not *_test.dart',
        ]),
      );
    });

    test('still rejects a test file outside test/ and integration_test/', () {
      const String file = 'apps/smriti/lib/flows/launch_test.dart';
      expect(
        fileIssues('smriti', file),
        orderedEquals(<dynamic>[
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

      final Random random = Random(7);
      const List<String> names = <String>[
        'a',
        'b_test.dart',
        'integration_test',
        'test',
        'x_test',
      ];
      for (int i = 0; i < 200; i++) {
        final int segmentCount = 1 + random.nextInt(5);
        final List<String> segments = <String>[
          for (int j = 0; j < segmentCount; j++)
            names[random.nextInt(names.length)],
        ];
        final String path = segments.join('/');
        final bool expected =
            path.endsWith('_test.dart') &&
            segments.take(segments.length - 1).contains('integration_test');
        expect(isIntegrationTest(path), expected, reason: path);
      }
    });
  });
}
