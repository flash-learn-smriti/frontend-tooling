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
        '---\nid: 01-01\npackages: [smriti]\n${tdd == null ? '' : 'tdd: $tdd\n'}'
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
    test('an integration_test file with 5 cases is over the limit of 4 (A3)', () {
      expect(
        caseIssues(null, <(String, int)>[(_kIntegration, 5)]),
        orderedEquals(<dynamic>[
          contains(
            '5 cases in $_kIntegration: an integration_test file takes at most 4',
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

    test('a characterize step with an integration_test file of 5 cases is over the limit of 4 (A3)', () {
      expect(
        caseIssues('characterize', <(String, int)>[(_kIntegration, 5)]),
        orderedEquals(<dynamic>[
          contains(
            '5 cases in $_kIntegration: an integration_test file takes at most 4',
          ),
        ]),
      );
    });

    test('a characterize step with 7 cases in all is still over its total of 6 (A3)', () {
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
        "---\nid: 01-01\npackages: [smriti]\nfiles:\n  - apps/smriti/lib/a.dart\ntests:\n  - file: apps/smriti/test/a_test.dart\n    cases:\n      - \"case\"\nverify:\n  - \"$command\"\n---\n# 01-01\n\n## Do\n\n- x\n\n## Don't\n\n- y\n";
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
            'verify "$command" runs on device chrome: only -d linux is supported',
          ),
        ]),
      );
    });

    test('rejects a verify of an integration_test file without -d linux (A4)', () {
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
            'verify "$command" runs test/foo_test.dart on a device: -d linux takes integration_test files only',
          ),
        ]),
      );
    });

    test('a verify with -x golden is not read as a whole-package run (A4)', () {
      expect(verifyIssues('$flutter -x golden test/a_test.dart'), isEmpty);
    });

    test('isDeviceCommand holds only for flutter test with -d linux or --device-id linux (property)', () {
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

  group('size rules over a whole step', () {
    test('a well-formed step has no size issue', () {
      expect(_sizeOf(_kSizeValid), isEmpty);
    });

    test('goal, package count and the agentctl self-hosting gate', () {
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst('tdd: strict\n', 'tdd: strict\ngoal: x\n'),
        ),
        <String>['$_kSizePath: format 2 has no goals: drop goal:'],
      );
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst(
            'packages: [smriti]',
            'packages: [smriti, design]',
          ),
        ),
        <String>['$_kSizePath: 2 packages: a step changes exactly one package'],
      );
      expect(
        _sizeOf(_kSizeValid.replaceFirst('packages: [smriti]', 'packages: []')),
        <String>['$_kSizePath: 0 packages: a step changes exactly one package'],
      );
      final String ownLib = _kSizeValid
          .replaceFirst('packages: [smriti]', 'packages: [tool/agentctl]')
          .replaceFirst('apps/smriti/lib/a.dart', 'tool/agentctl/lib/a.dart');
      expect(_sizeOf(ownLib), <String>[
        '$_kSizePath: tool/agentctl needs self_hosting: true in requirements.md',
      ]);
      expect(_sizeOf(ownLib, selfHosting: true), isEmpty);
    });

    test('test files: at most one, and at most six cases in all', () {
      expect(
        _sizeOf(
          _withTests(<(String, int)>[
            ('apps/smriti/test/a_test.dart', 1),
            ('apps/smriti/test/b_test.dart', 1),
          ]),
        ),
        <String>['$_kSizePath: 2 test files: at most one'],
      );
      expect(
        _sizeOf(
          _withTests(<(String, int)>[
            ('apps/smriti/test/a_test.dart', 4),
            ('apps/smriti/test/b_test.dart', 4),
          ]),
        ),
        <String>[
          '$_kSizePath: 2 test files: at most one',
          '$_kSizePath: 8 cases: at most 6',
        ],
      );
      expect(
        _sizeOf(
          _withTests(<(String, int)>[
            ('apps/smriti/test/a_test.dart', 1),
            ('apps/smriti/test/b_test.dart', 1),
          ]).replaceFirst('tdd: strict', 'tdd: characterize'),
        ),
        isEmpty,
      );
    });

    test('the file list: presence, count, lib/ placement and generated files', () {
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst('files:\n  - apps/smriti/lib/a.dart\n', ''),
        ),
        <String>[
          '$_kSizePath: files: is empty: list the lib/ files the step creates or changes',
        ],
      );
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst(
            'files:\n  - apps/smriti/lib/a.dart\n',
            'files: nope\n',
          ),
        ),
        <String>[
          '$_kSizePath: files must be a list',
          '$_kSizePath: files: is empty: list the lib/ files the step creates or changes',
        ],
      );
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst(
            'files:\n  - apps/smriti/lib/a.dart\n',
            'files:\n  - apps/smriti/lib/a.dart\n  - apps/smriti/lib/b.dart\n  - apps/smriti/lib/c.dart\n  - apps/smriti/lib/d.dart\n',
          ),
        ),
        <String>['$_kSizePath: 4 files: at most 3 hand-written lib/ files'],
      );
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst(
            'files:\n  - apps/smriti/lib/a.dart\n',
            'files:\n  - apps/smriti/lib/a.dart\n  - apps/smriti/lib/b.dart\n  - apps/smriti/lib/c.dart\n  - apps/smriti/AGENTS.md\n',
          ),
        ),
        isEmpty,
      );
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst(
            'apps/smriti/lib/a.dart',
            'apps/smriti/bin/a.dart',
          ),
        ),
        <String>[
          "$_kSizePath: files: apps/smriti/bin/a.dart is not under the package's lib/",
        ],
      );
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst(
            'apps/smriti/lib/a.dart',
            'apps/smriti/lib/a.freezed.dart',
          ),
        ),
        <String>[
          '$_kSizePath: files: apps/smriti/lib/a.freezed.dart is generated: list the file it is generated from',
        ],
      );
    });

    test('the agentctl package admits only its hand-written sources', () {
      final String own = _kSizeValid
          .replaceFirst('packages: [smriti]', 'packages: [tool/agentctl]')
          .replaceFirst('apps/smriti/lib/a.dart', 'tool/agentctl/lib/a.dart');
      expect(
        _sizeOf(
          own.replaceFirst(
            'tool/agentctl/lib/a.dart',
            'tool/agentctl/test/a_test.dart',
          ),
          selfHosting: true,
        ),
        <String>[
          '$_kSizePath: files: tool/agentctl/test/a_test.dart is not a hand-written non-test file under tool/agentctl',
        ],
      );
      expect(
        _sizeOf(
          own.replaceFirst(
            'tool/agentctl/lib/a.dart',
            'tool/agentctl/pubspec.yaml',
          ),
          selfHosting: true,
        ),
        <String>[
          '$_kSizePath: files: tool/agentctl/pubspec.yaml is not a hand-written non-test file under tool/agentctl',
        ],
      );
      expect(_sizeOf(own, selfHosting: true), isEmpty);
    });

    test('verify commands may not run codegen or a whole package', () {
      expect(_sizeOf(_withVerify('dart run build_runner build')), <String>[
        '$_kSizePath: verify "dart run build_runner build" runs codegen: the implementer runs `agentctl gen`, verify only checks',
      ]);
      expect(_sizeOf(_withVerify('just codegen')), <String>[
        '$_kSizePath: verify "just codegen" runs codegen: the implementer runs `agentctl gen`, verify only checks',
      ]);
      expect(_sizeOf(_withVerify('cd apps/smriti && flutter test --no-pub')), <
        String
      >[
        '$_kSizePath: verify "cd apps/smriti && flutter test --no-pub" runs a whole package or folder: name the test files',
      ]);
      expect(_sizeOf(_withVerify('just agentctl-test')), <String>[
        '$_kSizePath: verify "just agentctl-test" runs a whole package or folder: name the test files',
      ]);
      expect(_sizeOf(_withVerify('dart test test/a_test.dart')), isEmpty);
    });

    test('the Do section has at most six bullets and one nesting level', () {
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst(
            '- a\n',
            '- a\n- a2\n- a3\n- a4\n- a5\n- a6\n- a7\n',
          ),
        ),
        <String>['$_kSizePath: 7 Do bullets: at most 6'],
      );
      expect(
        _sizeOf(_kSizeValid.replaceFirst('- a\n', '- a\n    - nested\n')),
        <String>['$_kSizePath: Do is nested more than one level'],
      );
      expect(
        _sizeOf(_kSizeValid.replaceFirst("## Don't\n\n- b\n", '')),
        <String>['$_kSizePath: body has no "## Don\'t" section'],
      );
    });

    test('read: files over 8000 characters must name their sections', () {
      const String big = 'docs/big.md';
      expect(_sizeOf(_withRead(big), files: <String, String>{big: 'x' * 8001}), <
        String
      >[
        '$_kSizePath: read: docs/big.md is 8001 characters: name the sections it needs (`docs/big.md#Heading`)',
      ]);
      expect(
        _sizeOf(_withRead(big), files: <String, String>{big: 'x' * 8000}),
        isEmpty,
      );
      expect(
        _sizeOf(
          _withRead('$big#Goal'),
          files: <String, String>{big: 'x' * 8001},
        ),
        isEmpty,
      );
    });

    test('brief budgets are measured only when no other issue is found', () {
      final List<String> issues = _sizeOf(
        _kSizeValid,
        budgets: const Budgets(briefTokens: 1),
      );
      expect(issues, hasLength(2));
      expect(issues[0], startsWith('$_kSizePath: brief is about '));
      expect(
        issues[0],
        contains(
          ' tokens, over the 1-token budget: split the step or trim its read: and notes',
        ),
      );
      expect(issues[1], startsWith('$_kSizePath: test-writer brief is about '));
      expect(
        _sizeOf(
          _kSizeValid.replaceFirst('packages: [smriti]', 'packages: []'),
          budgets: const Budgets(briefTokens: 1),
        ).where((String m) => m.contains('budget')),
        isEmpty,
      );
    });
  });

  group('runsGoldens', () {
    const List<String> goldens = <String>[
      'apps/smriti/test/goldens/a_golden_test.dart',
    ];

    test('a flutter test run without a test path runs the goldens', () {
      expect(
        runsGoldens('cd apps/smriti && flutter test --no-pub', goldens),
        isTrue,
      );
      expect(
        runsGoldens('cd apps/smriti && flutter test test', goldens),
        isTrue,
      );
      expect(
        runsGoldens(
          'cd apps/smriti && flutter test test/goldens/a_golden_test.dart',
          goldens,
        ),
        isTrue,
      );
      expect(
        runsGoldens('cd apps/smriti && flutter test test/a_test.dart', goldens),
        isFalse,
      );
    });

    test('excluding the golden tag opts out', () {
      expect(
        runsGoldens(
          'cd apps/smriti && flutter test --exclude-tags golden',
          goldens,
        ),
        isFalse,
      );
      expect(
        runsGoldens(
          'cd apps/smriti && flutter test --exclude-tags=unit,golden',
          goldens,
        ),
        isFalse,
      );
      expect(
        runsGoldens(
          'cd apps/smriti && flutter test -x golden test/a_test.dart',
          goldens,
        ),
        isFalse,
      );
      expect(
        runsGoldens(
          'cd apps/smriti && flutter test --exclude-tags unit',
          goldens,
        ),
        isTrue,
      );
    });

    test('the run must cd into the package the goldens live in', () {
      expect(runsGoldens('flutter test', goldens), isFalse);
      expect(runsGoldens('cd apps/other && flutter test', goldens), isFalse);
      expect(runsGoldens('cd apps/smriti && dart test', goldens), isFalse);
      expect(
        runsGoldens('cd apps/smriti && flutter test', const <String>[]),
        isFalse,
      );
    });
  });
}

const String _kSizePath = 'docs/specs/topic/chains/01-a/01-01-a.md';

const String _kSizeBody =
    "# 01-01\n\n## Goal\n\nDo it.\n\n## Do\n\n- a\n\n## Don't\n\n- b\n";

const String _kSizeValid =
    '---\nid: 01-01\npackages: [smriti]\ntdd: strict\nfiles:\n  - apps/smriti/lib/a.dart\ntests:\n  - file: apps/smriti/test/a_test.dart\n    cases:\n      - "does a"\nverify:\n  - "cd apps/smriti && flutter test --no-pub test/a_test.dart"\n---\n$_kSizeBody';

String _cases(int n) =>
    <String>[for (int i = 0; i < n; i++) '      - "case $i"\n'].join();

String _withTests(List<(String, int)> files) => _kSizeValid.replaceFirst(
  'tests:\n  - file: apps/smriti/test/a_test.dart\n    cases:\n      - "does a"\n',
  <String>[
    'tests:\n',
    for (final (String file, int n) in files)
      '  - file: $file\n    cases:\n${_cases(n)}',
  ].join(),
);

String _withVerify(String command) => _kSizeValid.replaceFirst(
  'cd apps/smriti && flutter test --no-pub test/a_test.dart',
  command,
);

String _withRead(String entry) => _kSizeValid.replaceFirst(
  'tdd: strict\n',
  'tdd: strict\nread:\n  - $entry\n',
);

Workspace _sizeWs() =>
    Workspace('/w', RecordingShell(), files: MemoryFileStore())
      ..write('apps/smriti/pubspec.yaml', 'name: smriti\n')
      ..write('apps/smriti/linux/CMakeLists.txt', '')
      ..write('tool/agentctl/pubspec.yaml', 'name: agentctl\n');

List<String> _sizeOf(
  String source, {
  bool selfHosting = false,
  Budgets budgets = const Budgets(),
  Map<String, String> files = const <String, String>{},
}) {
  final Workspace ws = _sizeWs();
  files.forEach(ws.write);
  ws.write(_kSizePath, source);
  final Step step = Step.parse(_kSizePath, source);
  final Plan plan = Plan(
    'topic',
    'docs/specs/topic',
    <Chain>[
      Chain(1, 'docs/specs/topic/chains/01-a', <Step>[step]),
    ],
    <String>{},
    <String>[],
    selfHosting: selfHosting,
  );
  return sizeIssues(ws, plan, step, budgets);
}
