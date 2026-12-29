import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/step_rules.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kPath = 'docs/specs/topic/chains/01-a/01-01-a.md';

const String _kBody =
    "# 01-01\n\n## Goal\n\nDo it.\n\n## Do\n\n- a\n\n## Don't\n\n- b\n";

const String _kTestsBlock =
    'tests:\n  - file: apps/smriti/test/a_test.dart\n    cases:\n      - "does a"\n';

const String _kValid =
    '---\nid: 01-01\ntitle: Add thing\npackages: [smriti]\ntdd: strict\ncommit: "feat(smriti): add thing"\n'
    '$_kTestsBlock'
    'verify:\n  - "dart analyze"\n  - "cd apps/smriti && flutter test --no-pub test/a_test.dart"\n---\n$_kBody';

String _m(String message) => '$_kPath: $message';

Workspace _newWs() =>
    Workspace('/w', RecordingShell(), files: MemoryFileStore())
      ..write(
        'apps/smriti/pubspec.yaml',
        'name: smriti\nversion: 0.1.0\nenvironment:\n  flutter: ">=3.0.0"\n',
      )
      ..write('apps/smriti/linux/CMakeLists.txt', '')
      ..write('packages/design/pubspec.yaml', 'name: design\nversion: 0.1.0\n');

List<String> _issues(
  String source, {
  String expectedId = '01-01',
  int format = 4,
  bool measure = true,
  Map<String, String> files = const <String, String>{},
}) {
  final Workspace ws = _newWs();
  files.forEach(ws.write);
  ws.write(_kPath, source);
  final Step step = Step.parse(_kPath, source);
  final Plan plan = planOf(<List<Step>>[
    <Step>[step],
  ], format: format);
  return stepIssues(ws, plan, step, expectedId: expectedId, measure: measure);
}

void main() {
  group('stepIssues: identity and frontmatter', () {
    test('a well-formed step has no issues', () {
      expect(_issues(_kValid), isEmpty);
    });

    test('a step with no frontmatter reports only the parse issue', () {
      expect(_issues('# no frontmatter\n'), <String>[
        _m('missing YAML frontmatter'),
      ]);
    });

    test('the id and the file name must match the expected id', () {
      expect(_issues(_kValid.replaceFirst('id: 01-01', 'id: 01-02')), <String>[
        _m('id "01-02" should be "01-01"'),
      ]);
      expect(
        _issues(
          _kValid.replaceFirst('id: 01-01', 'id: 01-03'),
          expectedId: '01-03',
        ),
        <String>[_m('file name does not start with 01-03')],
      );
    });

    test('title, tdd and runner are checked, in that order', () {
      expect(
        _issues(
          _kValid
              .replaceFirst('id: 01-01', 'id: 01-02')
              .replaceFirst('title: Add thing', 'title: ""')
              .replaceFirst('tdd: strict', 'tdd: loose'),
        ),
        <String>[
          _m('id "01-02" should be "01-01"'),
          _m('title is empty'),
          _m('tdd must be one of strict|behaviour|none|characterize|refactor'),
        ],
      );
      expect(_issues(_kValid.replaceFirst('title: Add thing\n', '')), <String>[
        _m('title is empty'),
      ]);
      expect(
        _issues(
          _kValid.replaceFirst('tdd: strict\n', 'tdd: strict\nrunner: robot\n'),
        ),
        <String>[_m('runner must be one of agent|human')],
      );
      expect(
        _issues(
          _kValid.replaceFirst('tdd: strict\n', 'tdd: strict\nrunner: human\n'),
        ),
        isEmpty,
      );
    });
  });

  group('stepIssues: packages, decisions and reads', () {
    test('packages must be listed and known', () {
      expect(
        _issues(_kValid.replaceFirst('packages: [smriti]', 'packages: []')),
        <String>[
          _m('packages is empty'),
          _m(
            "test file apps/smriti/test/a_test.dart is not under a listed package's test/",
          ),
        ],
      );
      expect(
        _issues(
          _kValid.replaceFirst(
            'packages: [smriti]',
            'packages: [smriti, nope]',
          ),
        ),
        <String>[_m('unknown package "nope"')],
      );
    });

    test('a package listed twice is reported once, a distinct pair is not', () {
      expect(
        _issues(
          _kValid.replaceFirst(
            'packages: [smriti]',
            'packages: [smriti, smriti]',
          ),
        ),
        <String>[_m('packages lists "smriti" twice')],
      );
      expect(
        _issues(
          _kValid.replaceFirst(
            'packages: [smriti]',
            'packages: [smriti, design]',
          ),
        ).where((String i) => i.contains('twice')),
        isEmpty,
      );
    });

    test('decisions are checked only before format 4', () {
      final String source = _kValid.replaceFirst(
        'tdd: strict\n',
        'tdd: strict\ndecisions: [D9]\n',
      );
      expect(_issues(source, format: 3), <String>[
        _m('decision D9 is not in plan.md'),
      ]);
      expect(_issues(source), isEmpty);
    });

    test('read entries must exist and name a heading that exists', () {
      const Map<String, String> files = <String, String>{
        'docs/x.md': '## Real\n\nbody\n',
      };
      String withRead(String entry) => _kValid.replaceFirst(
        'tdd: strict\n',
        'tdd: strict\nread:\n  - $entry\n',
      );
      expect(_issues(withRead('apps/smriti/lib/nope.dart')), <String>[
        _m('read: apps/smriti/lib/nope.dart does not exist'),
      ]);
      expect(_issues(withRead('docs/gone.md#Real')), <String>[
        _m('read: docs/gone.md does not exist'),
      ]);
      expect(_issues(withRead('docs/x.md#Missing'), files: files), <String>[
        _m('read: docs/x.md has no heading "Missing"'),
      ]);
      expect(_issues(withRead('docs/x.md#Real'), files: files), isEmpty);
    });
  });

  group('stepIssues: verify, exemplar and commit', () {
    test('verify must name at least one command', () {
      expect(
        _issues(
          _kValid.replaceFirst(
            'verify:\n  - "dart analyze"\n  - "cd apps/smriti && flutter test --no-pub test/a_test.dart"\n',
            '',
          ),
        ),
        <String>[_m('verify has no commands')],
      );
    });

    test('the exemplar is checked only when measuring', () {
      final String source = _kValid.replaceFirst(
        'tdd: strict\n',
        'tdd: strict\nexemplar: apps/smriti/test/nope_test.dart\n',
      );
      expect(_issues(source), <String>[
        _m('exemplar: apps/smriti/test/nope_test.dart does not exist'),
      ]);
      expect(_issues(source, measure: false), isEmpty);
    });

    test('an exemplar must be a test file of at most 200 lines', () {
      String withExemplar(String path) => _kValid.replaceFirst(
        'tdd: strict\n',
        'tdd: strict\nexemplar: $path\n',
      );
      expect(
        _issues(
          withExemplar('apps/smriti/lib/a.dart'),
          files: <String, String>{'apps/smriti/lib/a.dart': 'x\n'},
        ),
        <String>[_m('exemplar: apps/smriti/lib/a.dart is not *_test.dart')],
      );
      expect(
        _issues(
          withExemplar('apps/smriti/test/long_test.dart'),
          files: <String, String>{
            'apps/smriti/test/long_test.dart': '\n' * 200,
          },
        ),
        isEmpty,
      );
      expect(
        _issues(
          withExemplar('apps/smriti/test/long_test.dart'),
          files: <String, String>{
            'apps/smriti/test/long_test.dart': '\n' * 201,
          },
        ),
        <String>[
          _m(
            'exemplar: apps/smriti/test/long_test.dart is 201 lines: at most 200 (pick a shorter test)',
          ),
        ],
      );
    });

    test('the commit must be a conventional subject without a tag', () {
      expect(
        _issues(
          _kValid.replaceFirst(
            'commit: "feat(smriti): add thing"',
            'commit: "did stuff"',
          ),
        ),
        <String>[_m('commit "did stuff" is not a conventional-commit subject')],
      );
      expect(
        _issues(
          _kValid.replaceFirst(
            'commit: "feat(smriti): add thing"',
            'commit: "feat(smriti): add thing [x]"',
          ),
        ),
        <String>[_m('commit must not carry a tag — the tooling appends it')],
      );
    });
  });

  group('stepIssues: tests, tdd modes and cases', () {
    test('a non-none tdd step needs a tests entry; none does not', () {
      expect(_issues(_kValid.replaceFirst(_kTestsBlock, '')), <String>[
        _m('tdd: strict needs at least one tests entry'),
      ]);
      expect(
        _issues(
          _kValid
              .replaceFirst(_kTestsBlock, '')
              .replaceFirst('tdd: strict', 'tdd: none'),
        ),
        isEmpty,
      );
    });

    test('tests must be a list', () {
      expect(
        _issues(_kValid.replaceFirst(_kTestsBlock, 'tests: nope\n')),
        <String>[
          _m('tests must be a list'),
          _m('tdd: strict needs at least one tests entry'),
        ],
      );
    });

    test(
      'characterize cannot declare stubs and refactor cannot declare tests',
      () {
        expect(
          _issues(
            _kValid.replaceFirst(
              'tdd: strict',
              'tdd: characterize\nstubs: "x"',
            ),
          ),
          <String>[_m('tdd: characterize cannot declare stubs')],
        );
        expect(
          _issues(_kValid.replaceFirst('tdd: strict', 'tdd: refactor')),
          <String>[_m('tdd: refactor cannot declare tests')],
        );
      },
    );

    test(
      'each test file is *_test.dart, under a listed package, and lists cases',
      () {
        expect(
          _issues(
            _kValid.replaceFirst(
              'apps/smriti/test/a_test.dart',
              'apps/smriti/test/a.dart',
            ),
          ),
          <String>[_m('test file apps/smriti/test/a.dart is not *_test.dart')],
        );
        expect(
          _issues(
            _kValid.replaceFirst(
              'apps/smriti/test/a_test.dart',
              'packages/design/test/a_test.dart',
            ),
          ),
          <String>[
            _m(
              "test file packages/design/test/a_test.dart is not under a listed package's test/",
            ),
          ],
        );
        expect(
          _issues(
            _kValid.replaceFirst(
              '    cases:\n      - "does a"\n',
              '    cases: []\n',
            ),
          ),
          <String>[_m('test file apps/smriti/test/a_test.dart lists no cases')],
        );
        expect(_issues(_kValid.replaceFirst('"does a"', '"  "')), <String>[
          _m('empty case name in apps/smriti/test/a_test.dart'),
        ]);
        expect(
          _issues(
            _kValid.replaceFirst(
              '      - "does a"\n',
              '      - "does a"\n      - "does a"\n',
            ),
          ),
          <String>[
            _m('duplicate case "does a" in apps/smriti/test/a_test.dart'),
          ],
        );
      },
    );

    test('passes_at_red names existing cases and leaves one to fail', () {
      String withRed(String value) => _kValid.replaceFirst(
        'tdd: strict\n',
        'tdd: strict\npasses_at_red: $value\n',
      );
      expect(_issues(withRed('nope')), <String>[
        _m('passes_at_red must be a list of case names'),
      ]);
      expect(_issues(withRed('["zz"]')), <String>[
        _m('passes_at_red: "zz" is not a case of this step'),
      ]);
      expect(_issues(withRed('["does a"]')), <String>[
        _m('passes_at_red names every case; at least one must fail at red'),
      ]);
    });

    test('forbid patterns must compile and be lists', () {
      final List<String> broken = _issues(
        _kValid.replaceFirst('tdd: strict\n', 'tdd: strict\nforbid: ["["]\n'),
      );
      expect(broken, hasLength(1));
      expect(
        broken.single,
        startsWith(_m('forbid pattern "[" does not compile: ')),
      );
      expect(
        _issues(
          _kValid.replaceFirst('tdd: strict\n', 'tdd: strict\nforbid: "x"\n'),
        ),
        <String>[_m('forbid must be a list of regexes')],
      );
      expect(
        _issues(
          _kValid.replaceFirst(
            'tdd: strict\n',
            'tdd: strict\nforbid_tests: "x"\n',
          ),
        ),
        <String>[_m('forbid_tests must be a list of regexes')],
      );
    });
  });

  group('stepIssues: goldens, bench and body', () {
    test('goldens and bench must be lists of correctly named files', () {
      expect(
        _issues(
          _kValid.replaceFirst('tdd: strict\n', 'tdd: strict\ngoldens: "x"\n'),
        ),
        <String>[_m('goldens must be a list of files')],
      );
      expect(
        _issues(
          _kValid.replaceFirst(
            'tdd: strict\n',
            'tdd: strict\ngoldens: ["apps/smriti/test/goldens/a_test.dart"]\n',
          ),
        ),
        <String>[
          _m(
            'goldens: apps/smriti/test/goldens/a_test.dart is not *_golden_test.dart',
          ),
        ],
      );
      expect(
        _issues(
          _kValid.replaceFirst(
            'tdd: strict\n',
            'tdd: strict\ngoldens: ["apps/smriti/test/a_golden_test.dart"]\n',
          ),
        ),
        <String>[
          _m(
            "goldens: apps/smriti/test/a_golden_test.dart is not under a listed package's test/goldens/",
          ),
        ],
      );
      expect(
        _issues(
          _kValid.replaceFirst(
            'tdd: strict\n',
            'tdd: strict\nbench: ["apps/smriti/lib/x.dart"]\n',
          ),
        ),
        <String>[
          _m('bench: apps/smriti/lib/x.dart is not *_benchmark.dart'),
          _m(
            "bench: apps/smriti/lib/x.dart is not under a listed package's benchmark/",
          ),
        ],
      );
    });

    test('a tdd none step cannot declare goldens', () {
      expect(
        _issues(
          _kValid
              .replaceFirst('tdd: strict', 'tdd: none')
              .replaceFirst(
                'tdd: none\n',
                'tdd: none\ngoldens: ["apps/smriti/test/goldens/a_golden_test.dart"]\n',
              ),
        ),
        <String>[_m('a tdd: none step cannot declare goldens')],
      );
    });

    test('a non-human verify may not run the declared goldens', () {
      final String source = _kValid
          .replaceFirst(
            'tdd: strict\n',
            'tdd: strict\ngoldens: ["apps/smriti/test/goldens/a_golden_test.dart"]\n',
          )
          .replaceFirst(
            'flutter test --no-pub test/a_test.dart"',
            'flutter test --no-pub test/goldens/"',
          );
      expect(_issues(source), <String>[
        _m(
          'verify "cd apps/smriti && flutter test --no-pub test/goldens/" runs the declared goldens, which only snap re-renders — add --exclude-tags golden or name test paths',
        ),
      ]);
      expect(
        _issues(
          source.replaceFirst('tdd: strict\n', 'tdd: strict\nrunner: human\n'),
        ),
        isEmpty,
      );
    });

    test('the body needs a Goal and a Do section', () {
      expect(
        _issues(_kValid.replaceFirst('## Goal\n\nDo it.\n\n', '')),
        <String>[_m('body has no "## Goal" section')],
      );
      expect(_issues(_kValid.replaceFirst('## Do\n\n- a\n\n', '')), <String>[
        _m('body has no "## Do" section'),
      ]);
    });
  });
}
