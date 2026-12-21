import 'dart:math';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_size_rules.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kIntegration =
    'apps/smriti/integration_test/flows/launch_test.dart';

void main() {
  Workspace newWs() {
    final Workspace ws =
        Workspace('/w', RecordingShell(), files: MemoryFileStore())
          ..write('apps/smriti/pubspec.yaml', 'name: smriti\n')
          ..write('apps/smriti/linux/CMakeLists.txt', '');
    return ws;
  }

  List<String> caseIssues(String? tdd, List<(String, int)> files) {
    final Workspace ws = newWs();
    final String tests = <String>[
      for (final (String file, int n) in files)
        '  - file: $file\n    cases:\n${<String>[for (int i = 0; i < n; i++) '      - "case $i"\n'].join()}',
    ].join();
    final String source =
        '---\nid: 01-01\npackages: [smriti]\n'
        '${tdd == null ? '' : 'tdd: $tdd\n'}'
        'files:\n  - apps/smriti/lib/a.dart\n'
        "tests:\n$tests---\n# 01-01\n\n## Do\n\n- x\n\n## Don't\n\n- y\n";
    final Step step = Step.parse(
      'docs/specs/topic/chains/01-a/01-01-a.md',
      source,
    );
    ws.write(step.path, source);
    final Plan plan = planOf(<List<Step>>[
      <Step>[step],
    ], format: 4);
    return sizeIssues(
      ws,
      plan,
      step,
      const Budgets(),
    ).where((String m) => m.contains(' cases')).toList();
  }

  group('step size rules', () {
    test('an integration_test file with 5 cases is over the limit of 4 '
        '(A3)', () {
      expect(
        caseIssues(null, <(String, int)>[(_kIntegration, 5)]),
        orderedEquals(<dynamic>[
          contains(
            '5 cases in $_kIntegration: an integration_test file takes at '
            'most 4',
          ),
        ]),
      );
    });

    test('an integration_test file with 4 cases has no size issue (A3)', () {
      expect(caseIssues(null, <(String, int)>[(_kIntegration, 4)]), isEmpty);
    });

    test('a test/ file with 6 cases still has no size issue (A3)', () {
      expect(
        caseIssues(null, <(String, int)>[('apps/smriti/test/a_test.dart', 6)]),
        isEmpty,
      );
    });

    test('a characterize step with an integration_test file of 5 cases is '
        'over the limit of 4 (A3)', () {
      expect(
        caseIssues('characterize', <(String, int)>[(_kIntegration, 5)]),
        orderedEquals(<dynamic>[
          contains(
            '5 cases in $_kIntegration: an integration_test file takes at '
            'most 4',
          ),
        ]),
      );
    });

    test('a characterize step with 7 cases in all is still over its total of '
        '6 (A3)', () {
      expect(
        caseIssues('characterize', <(String, int)>[
          ('apps/smriti/test/a_test.dart', 4),
          (_kIntegration, 3),
        ]),
        orderedEquals(<dynamic>[contains('7 cases: at most $maxCases')]),
      );
    });
  });

  List<String> verifyIssues(String command) {
    final Workspace ws = newWs();
    final String source =
        '---\nid: 01-01\npackages: [smriti]\n'
        'files:\n  - apps/smriti/lib/a.dart\n'
        'tests:\n  - file: apps/smriti/test/a_test.dart\n    cases:\n'
        '      - "case"\n'
        'verify:\n  - "$command"\n'
        "---\n# 01-01\n\n## Do\n\n- x\n\n## Don't\n\n- y\n";
    final Step step = Step.parse(
      'docs/specs/topic/chains/01-a/01-01-a.md',
      source,
    );
    ws.write(step.path, source);
    final Plan plan = planOf(<List<Step>>[
      <Step>[step],
    ], format: 4);
    return sizeIssues(
      ws,
      plan,
      step,
      const Budgets(),
    ).where((String m) => m.contains('verify')).toList();
  }

  group('device verify', () {
    const String flutter = 'cd apps/smriti && flutter test --no-pub';
    const String file = 'integration_test/flows/launch_test.dart';

    test('accepts a -d linux verify of one integration_test file (A4)', () {
      expect(verifyIssues('$flutter -d linux $file'), isEmpty);
    });

    test('rejects a verify on a device other than linux (A4)', () {
      const String command = '$flutter -d chrome $file';
      expect(
        verifyIssues(command),
        orderedEquals(<dynamic>[
          contains(
            'verify "$command" runs on device chrome: only -d linux is '
            'supported',
          ),
        ]),
      );
    });

    test('rejects a verify of an integration_test file without -d linux '
        '(A4)', () {
      const String command = '$flutter $file';
      expect(
        verifyIssues(command),
        orderedEquals(<dynamic>[
          contains(
            'verify "$command" runs an integration_test file without -d linux',
          ),
        ]),
      );
    });

    test('rejects a -d linux verify of a test/ file (A4)', () {
      const String command = '$flutter -d linux test/foo_test.dart';
      expect(
        verifyIssues(command),
        orderedEquals(<dynamic>[
          contains(
            'verify "$command" runs test/foo_test.dart on a device: -d linux '
            'takes integration_test files only',
          ),
        ]),
      );
    });

    test('a verify with -x golden is not read as a whole-package run '
        '(A4)', () {
      expect(verifyIssues('$flutter -x golden test/a_test.dart'), isEmpty);
    });

    test('isDeviceCommand holds only for flutter test with -d linux or '
        '--device-id linux (property)', () {
      expect(isDeviceCommand('flutter test --no-pub -d linux x'), isTrue);
      expect(isDeviceCommand('flutter test --device-id linux x'), isTrue);
      expect(isDeviceCommand('flutter test -d chrome x'), isFalse);
      expect(isDeviceCommand('dart test -d linux x'), isFalse);
      expect(isDeviceCommand('dart analyze'), isFalse);
      final Random random = Random(7);
      const List<String> runners = <String>['flutter test', 'dart test'];
      const List<String?> devices = <String?>[null, 'linux', 'chrome', 'macos'];
      const List<String> flags = <String>['-d', '--device-id'];
      const List<String> extras = <String>[
        '--no-pub',
        '-x golden',
        '--reporter json',
        '',
      ];
      for (int i = 0; i < 200; i++) {
        final String runner = runners[random.nextInt(runners.length)];
        final String? device = devices[random.nextInt(devices.length)];
        final String flag = flags[random.nextInt(flags.length)];
        final String extra = extras[random.nextInt(extras.length)];
        final String command =
            '$runner $extra ${device == null ? '' : '$flag $device'} '
            'integration_test/a_test.dart';
        expect(
          isDeviceCommand(command),
          runner == 'flutter test' && device == 'linux',
          reason: command,
        );
      }
    });
  });
}
