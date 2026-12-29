import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

class _RecordingFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

class _BadRule extends LintRule {
  _BadRule({this.needsUnit = false});

  @override
  final bool needsUnit;
  final List<CompilationUnit?> units = <CompilationUnit?>[];

  @override
  String get id => 'smriti/bad';

  @override
  String get guide => 'docs/guides/code_style.md#Naming';

  @override
  bool appliesTo(String path) => path.startsWith('packages/');

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    units.add(unit);
    final List<String> lines = source.split('\n');
    return <LintViolation>[
      for (int i = 0; i < lines.length; i++)
        if (lines[i].contains('BAD')) violation(path, i + 1, 'no BAD'),
    ];
  }
}

class _Spy extends LintRule {
  _Spy(
    this.id, {
    this.crossFile = false,
    this.needsUnit = false,
    this.applies = _packages,
    this.emit = const <String>[],
  });

  static bool _packages(String path) => path.startsWith('packages/');

  @override
  final String id;
  @override
  final bool crossFile;
  @override
  final bool needsUnit;
  final bool Function(String) applies;
  final List<String> emit;
  final List<Map<String, String>> prepared = <Map<String, String>>[];
  final List<String> checked = <String>[];
  final List<CompilationUnit?> units = <CompilationUnit?>[];
  bool Function(String path) reportsOnFn = (String _) => true;
  bool Function(String path, String source) mayReportFn = (
    String _,
    String _,
  ) => true;

  @override
  String get guide => 'docs/guides/code_style.md#Naming';

  @override
  bool appliesTo(String path) => applies(path);

  @override
  bool reportsOn(String path) => reportsOnFn(path);

  @override
  bool mayReport(String path, String source) => mayReportFn(path, source);

  @override
  void prepare(Map<String, String> sources) => prepared.add(sources);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    checked.add(path);
    units.add(unit);
    return <LintViolation>[for (final String m in emit) violation(path, 1, m)];
  }
}

class _Resolving extends _Spy {
  _Resolving() : super('smriti/res', crossFile: true);

  int resolved = 0;

  @override
  Future<void> resolve(
    String root,
    Set<String> targets,
    Map<String, String> sources,
  ) async => resolved++;
}

void main() {
  setUpAll(kFixtureHost.applyLayout);
  const String path = 'packages/a/lib/a.dart';

  List<String> run(String src, {String file = path}) => <String>[
    for (final LintViolation v in LintEngine(<LintRule>[
      _BadRule(),
    ]).run(<String, String>{file: src}))
      '${v.line} ${v.rule}: ${v.message}',
  ];

  test(
    'reports path, line, rule id, message and guide, sorted by path then line',
    () {
      final List<LintViolation> v = LintEngine(<LintRule>[_BadRule()]).run(
        <String, String>{'packages/b/lib/b.dart': 'BAD\n', path: 'ok\nBAD\n'},
      );
      expect(v.map((LintViolation x) => '$x'), <String>[
        '$path:2 smriti/bad: no BAD (docs/guides/code_style.md#Naming)',
        'packages/b/lib/b.dart:1 smriti/bad: no BAD (docs/guides/code_style.md#Naming)',
      ]);
    },
  );

  test('runs a rule only on paths it applies to', () {
    expect(run('BAD\n', file: 'apps/x/lib/a.dart'), isEmpty);
  });

  test('parses the unit only for a rule that needs it', () {
    final _BadRule plain = _BadRule();
    final _BadRule ast = _BadRule(needsUnit: true);
    LintEngine(<LintRule>[plain]).run(<String, String>{path: 'class A {}\n'});
    LintEngine(<LintRule>[ast]).run(<String, String>{path: 'class A {}\n'});
    expect(plain.units, <void>[null]);
    expect(ast.units.single!.declarations, hasLength(1));
  });

  test('ids lists every rule, then smriti/lint-allow', () {
    expect(LintEngine(<LintRule>[_BadRule(), ClockRule()]).ids, <String>[
      'smriti/bad',
      'smriti/clock',
      'smriti/lint-allow',
    ]);
  });

  test(
    'defaultLintRules holds every shipped rule, each with a guide anchor',
    () {
      final List<LintRule> rules = defaultLintRules();
      expect(rules.map((LintRule r) => r.id), <String>[
        'smriti/agents-ponytail-exists',
        'smriti/agents-symbols',
        'smriti/analysis-include',
        'smriti/analytics-name',
        'smriti/arb-bn-script',
        'smriti/arb-descriptions',
        'smriti/arb-parity',
        'smriti/arb-unused',
        'smriti/bloc-barrel-import',
        'smriti/bloc-handlers',
        'smriti/bloc-layout',
        'smriti/boundary-test-imports',
        'smriti/boundary-test-real',
        'smriti/called-zero',
        'smriti/caret-constraint',
        'smriti/catch-is-rethrow',
        'smriti/clock',
        'smriti/comments',
        'smriti/const-alias',
        'smriti/domain-pure',
        'smriti/duplicate-test-double',
        'smriti/duplicate-test',
        'smriti/emit-after-await',
        'smriti/end-of-test-teardown',
        'smriti/enum-suffix',
        'smriti/enum-switch-wildcard',
        'smriti/expression-cast',
        'smriti/fallback-coverage',
        'smriti/fallback-values',
        'smriti/feature-anatomy',
        'smriti/file-class-match',
        'smriti/file-length',
        'smriti/finder-denylist',
        'smriti/freezed-models',
        'smriti/function-length',
        'smriti/gate-pattern-exception',
        'smriti/golden-config',
        'smriti/hard-coded-color',
        'smriti/hard-coded-layout',
        'smriti/hard-coded-type',
        'smriti/identity-expected',
        'smriti/ignore-allowlist',
        'smriti/intent-action-pair',
        'smriti/io-conditional',
        'smriti/l10n-delegates',
        'smriti/left-to-null',
        'smriti/literal-ui-string',
        'smriti/narrow-entry',
        'smriti/no-nosuchmethod',
        'smriti/notification-bypass',
        'smriti/one-public-type',
        'smriti/page-structure',
        'smriti/page-view-suffix',
        'smriti/ponytail-known-gaps',
        'smriti/private-doc-link',
        'smriti/pump-and-settle',
        'smriti/pure-entry',
        'smriti/random-bound',
        'smriti/raw-exception',
        'smriti/repository-either',
        'smriti/repository-interface-suffix',
        'smriti/shadowed-stub',
        'smriti/spacing-token',
        'smriti/stale-codegen',
        'smriti/stray-gitkeep',
        'smriti/stream-handle-error',
        'smriti/test-constants',
        'smriti/test-mirror',
        'smriti/test-name',
        'smriti/test-src-imports',
        'smriti/ui-config-local',
        'smriti/ui-config-shared',
        'smriti/unordered-matchers',
        'smriti/unreported-failure',
        'smriti/unused-dependency',
        'smriti/usecase-depth',
        'smriti/usecase-shape',
        'smriti/vacuous-asserts',
        'smriti/verify-once',
        'smriti/wall-clock-wait',
        'smriti/widget-test-real-bloc',
      ]);
      for (final LintRule r in rules) {
        expect(r.guide, matches(RegExp(r'^docs/guides/\w+\.md#.+')));
      }
    },
  );

  group('lint-allow', () {
    test('silences that rule on the line below, with an em dash or ASCII separator', () {
      expect(run('// lint-allow: smriti/bad — fixture text\nBAD\n'), isEmpty);
      expect(run('  // lint-allow: smriti/bad -- fixture\n  BAD\n'), isEmpty);
    });

    test('does not silence the same rule on another line', () {
      expect(run('// lint-allow: smriti/bad — why\nBAD\nBAD\n'), <String>[
        '3 smriti/bad: no BAD',
      ]);
    });

    test(
      'an unknown id is a smriti/lint-allow violation and silences nothing',
      () {
        expect(run('// lint-allow: smriti/nope — why\nBAD\n'), <String>[
          '1 smriti/lint-allow: unknown rule `smriti/nope`; known: smriti/bad',
          '2 smriti/bad: no BAD',
        ]);
      },
    );

    test('a missing reason is a violation and silences nothing', () {
      for (final String src in <String>[
        '// lint-allow: smriti/bad\nBAD\n',
        '// lint-allow: smriti/bad —   \nBAD\n',
      ]) {
        expect(run(src), <String>[
          '1 smriti/lint-allow: needs a reason: `// lint-allow: smriti/bad — <reason>`',
          '2 smriti/bad: no BAD',
        ]);
      }
    });

    test('an allow that silences nothing is a violation', () {
      expect(run('// lint-allow: smriti/bad — stale\nfine\n'), <String>[
        '1 smriti/lint-allow: silences nothing: no smriti/bad violation on line 2',
      ]);
    });

    test('a reason citing a plan, step, chain, brief or spec is a violation and silences nothing', () {
      for (final String reason in <String>[
        'the plan needs it',
        'PLAN says so',
        "the plan's rule",
        "step's output",
        'the chain spec',
        'a brief',
        'this step',
        'the step still needs it',
      ]) {
        expect(run('// lint-allow: smriti/bad — $reason\nBAD\n'), <String>[
          "1 smriti/lint-allow: a lint-allow reason names the code's real limitation, not the plan or step that produced it",
          '2 smriti/bad: no BAD',
        ]);
      }
    });

    test(
      'a reason naming a real limitation with a step failure still silences',
      () {
        expect(
          run(
            '// lint-allow: smriti/bad — sign-out always completes; SignOutReport carries the step failure as a value\nBAD\n',
          ),
          isEmpty,
        );
        expect(
          run(
            '// lint-allow: smriti/bad — the step  failure is a value\nBAD\n',
          ),
          isEmpty,
        );
      },
    );

    test(
      'words that only contain a workflow word do not count as citing it',
      () {
        for (final String reason in <String>[
          'the planner caches results',
          'an explanation of the cache',
          'a specimen fixture',
          'a chainsaw',
          'the steps differ by locale',
          'the next step is manual',
        ]) {
          expect(run('// lint-allow: smriti/bad — $reason\nBAD\n'), isEmpty);
        }
      },
    );

    test('an allow on a file the rule does not apply to silences nothing', () {
      expect(
        run(
          '// lint-allow: smriti/bad — why\nBAD\n',
          file: 'apps/x/lib/a.dart',
        ),
        <String>[
          '1 smriti/lint-allow: silences nothing: no smriti/bad violation on line 2',
        ],
      );
    });

    test('a malformed allow and an allow of smriti/lint-allow itself are violations', () {
      expect(run('// lint-allow smriti/bad — why\n'), <String>[
        '1 smriti/lint-allow: write `// lint-allow: smriti/<rule> — <reason>`',
      ]);
      expect(run('// lint-allow: smriti/lint-allow — why\n'), <String>[
        '1 smriti/lint-allow: smriti/lint-allow cannot be silenced',
      ]);
    });
  });

  group('pinned engine behaviour', () {
    test('a crossFile rule is prepared with the appliesTo-filtered workspace overlaid by targets', () {
      final _Spy cross = _Spy(
        'smriti/cross',
        crossFile: true,
        applies: (String p) => p.endsWith('.dart'),
      );
      int calls = 0;
      LintEngine(<LintRule>[cross]).run(
        <String, String>{'a.dart': 'target', 'notes.md': 'skip'},
        workspace: () {
          calls++;
          return <String, String>{
            'a.dart': 'workspace',
            'b.dart': 'ws-b',
            'c.txt': 'ws-c',
          };
        },
      );
      expect(calls, 1);
      expect(cross.prepared.single, <String, String>{
        'a.dart': 'target',
        'b.dart': 'ws-b',
      });
    });

    test('two applying crossFile rules read the workspace once and each get their own filtered pool', () {
      final _Spy dart = _Spy(
        'smriti/one',
        crossFile: true,
        applies: (String p) => p.endsWith('.dart'),
      );
      final _Spy all = _Spy(
        'smriti/two',
        crossFile: true,
        applies: (_) => true,
      );
      int calls = 0;
      LintEngine(<LintRule>[dart, all]).run(
        <String, String>{'a.dart': 'target'},
        workspace: () {
          calls++;
          return <String, String>{'a.dart': 'ws', 'x.txt': 'ws-x'};
        },
      );
      expect(calls, 1);
      expect(dart.prepared.single.keys, <String>['a.dart']);
      expect(all.prepared.single, <String, String>{
        'a.dart': 'target',
        'x.txt': 'ws-x',
      });
    });

    test(
      'the workspace is not read when no crossFile rule applies to a target',
      () {
        final _Spy cross = _Spy(
          'smriti/cross',
          crossFile: true,
          applies: (String p) => p.endsWith('.md'),
        );
        final _Spy plain = _Spy('smriti/plain');
        int calls = 0;
        LintEngine(<LintRule>[cross, plain]).run(
          <String, String>{path: 'x'},
          workspace: () {
            calls++;
            return <String, String>{};
          },
        );
        expect(calls, 0);
        expect(plain.prepared.single, <String, String>{path: 'x'});
      },
    );

    test('a non-crossFile rule is prepared with the targets only', () {
      final _Spy plain = _Spy('smriti/plain');
      LintEngine(<LintRule>[plain]).run(<String, String>{
        path: 'x',
        'apps/y.dart': 'y',
      }, workspace: () => <String, String>{'packages/z.dart': 'z'});
      expect(plain.prepared.single, <String, String>{path: 'x'});
    });

    test(
      'a rule is checked on every target it applies to, in target order',
      () {
        final _Spy plain = _Spy('smriti/plain');
        LintEngine(<LintRule>[plain]).run(<String, String>{
          'packages/b.dart': '',
          'apps/z.dart': '',
          'packages/a.dart': '',
        });
        expect(plain.checked, <String>['packages/b.dart', 'packages/a.dart']);
      },
    );

    test('a lint-allow on a rule that applies but reports nothing silences nothing', () {
      final _Spy quiet = _Spy('smriti/quiet');
      final List<LintViolation> v = LintEngine(<LintRule>[
        quiet,
      ]).run(<String, String>{path: '// lint-allow: smriti/quiet — why\nx\n'});
      expect(v.map((LintViolation x) => x.message), <String>[
        'silences nothing: no smriti/quiet violation on line 2',
      ]);
    });

    test(
      'an unknown id lists the known ids sorted, not in registration order',
      () {
        final List<LintViolation> v = LintEngine(<LintRule>[
          _Spy('smriti/zeta'),
          _Spy('smriti/alpha'),
          _Spy('smriti/mid'),
        ]).run(<String, String>{path: '// lint-allow: smriti/nope — why\n'});
        expect(
          v.single.message,
          'unknown rule `smriti/nope`; known: smriti/alpha, smriti/mid, smriti/zeta',
        );
      },
    );

    test(
      'a line containing lint-allow that is not an allow comment is ignored',
      () {
        expect(
          run(
            "final s = 'lint-allow: smriti/bad';\n"
            'final t = 1; // lint-allow: smriti/bad — why\n'
            'BAD\n',
          ),
          <String>['3 smriti/bad: no BAD'],
        );
      },
    );

    test('an allow comment with a tab after the id still gives a reason', () {
      expect(run('// lint-allow: smriti/bad\tfixture\nBAD\n'), isEmpty);
    });

    test('a bare lint-allow comment is a malformed allow', () {
      expect(run('//lint-allow\n'), <String>[
        '1 smriti/lint-allow: write `// lint-allow: smriti/<rule> — <reason>`',
      ]);
    });

    test(
      'lint-allow problems come after kept violations in emission order',
      () {
        expect(run('BAD\n// lint-allow: smriti/bad — stale\nfine\n'), <String>[
          '1 smriti/bad: no BAD',
          '2 smriti/lint-allow: silences nothing: no smriti/bad violation on line 3',
        ]);
      },
    );

    test(
      'violations tied on path, line and rule keep their emission order',
      () {
        final List<LintViolation> v = LintEngine(<LintRule>[
          _Spy('smriti/tie', emit: <String>['first', 'second', 'third']),
        ]).run(<String, String>{path: 'x\n'});
        expect(v.map((LintViolation x) => x.message), <String>[
          'first',
          'second',
          'third',
        ]);
      },
    );

    test('violations tied on path and line sort by rule id', () {
      final List<LintViolation> v = LintEngine(<LintRule>[
        _Spy('smriti/b', emit: <String>['m']),
        _Spy('smriti/a', emit: <String>['m']),
      ]).run(<String, String>{path: 'x\n'});
      expect(v.map((LintViolation x) => x.rule), <String>[
        'smriti/a',
        'smriti/b',
      ]);
    });

    test(
      'a target with no applicable rule is still scanned for lint-allow',
      () {
        final List<LintViolation> v = LintEngine(
          <LintRule>[_Spy('smriti/p')],
        ).run(<String, String>{'apps/x.dart': '// lint-allow: smriti/p — r\n'});
        expect(v.single.rule, 'smriti/lint-allow');
      },
    );
  });

  group('run and lint-allow ordering', () {
    List<String> lines(Map<String, String> targets, List<LintRule> rules) =>
        <String>[
          for (final LintViolation v in LintEngine(rules).run(targets))
            '${v.line} ${v.rule}: ${v.message}',
        ];

    test('an empty target map reports nothing', () {
      expect(lines(<String, String>{}, <LintRule>[_BadRule()]), isEmpty);
    });

    test('violations from different rules are merged in line order', () {
      expect(
        lines(
          <String, String>{path: 'ok\nBAD\n'},
          <LintRule>[
            _Spy('smriti/aaa', emit: <String>['x']),
            _BadRule(),
          ],
        ),
        <String>['1 smriti/aaa: x', '2 smriti/bad: no BAD'],
      );
    });

    test('one allow silences every matching violation on the line below', () {
      expect(
        lines(
          <String, String>{path: '// lint-allow: smriti/bad — fixture\nBAD\n'},
          <LintRule>[_BadRule(), _BadRule()],
        ),
        isEmpty,
      );
    });

    test('an allow that is not the first thing on its line is ignored', () {
      expect(run('var a = 1; // lint-allow: smriti/bad — why\nBAD\n'), <String>[
        '2 smriti/bad: no BAD',
      ]);
    });

    test('a comment that only mentions lint-allow is ignored', () {
      expect(run('// see lint-allow docs\nBAD\n'), <String>[
        '2 smriti/bad: no BAD',
      ]);
    });

    test('en dash and single hyphen separators give a reason', () {
      expect(run('// lint-allow: smriti/bad – fixture\nBAD\n'), isEmpty);
      expect(run('// lint-allow: smriti/bad - fixture\nBAD\n'), isEmpty);
    });

    test('the unknown-rule message lists known ids sorted', () {
      expect(
        lines(
          <String, String>{path: '// lint-allow: smriti/nope — why\n'},
          <LintRule>[_Spy('smriti/zeta'), _Spy('smriti/alpha')],
        ),
        <String>[
          '1 smriti/lint-allow: unknown rule `smriti/nope`; known: smriti/alpha, smriti/zeta',
        ],
      );
    });

    test(
      'an allow problem and a rule violation on one line sort by rule id',
      () {
        expect(
          lines(
            <String, String>{path: '// lint-allow smriti/bad — why\n'},
            <LintRule>[
              _Spy('smriti/aaa', emit: <String>['x']),
            ],
          ),
          <String>[
            '1 smriti/aaa: x',
            '1 smriti/lint-allow: write `// lint-allow: smriti/<rule> — <reason>`',
          ],
        );
      },
    );
  });

  group('gating hooks (need LintRule.reportsOn / mayReport)', () {
    test('crossFile reportsOn false everywhere: not prepared, not checked, workspace unread', () {
      final _Spy cross = _Spy('smriti/cross', crossFile: true)
        ..reportsOnFn = (_) => false;
      int calls = 0;
      LintEngine(<LintRule>[cross]).run(
        <String, String>{path: 'x', 'packages/b/lib/b.dart': 'y'},
        workspace: () {
          calls++;
          return <String, String>{};
        },
      );
      expect(calls, 0);
      expect(cross.prepared, isEmpty);
      expect(cross.checked, isEmpty);
    });

    test(
      'a non-crossFile rule with reportsOn false everywhere is not prepared',
      () {
        final _Spy plain = _Spy('smriti/plain')..reportsOnFn = (_) => false;
        LintEngine(<LintRule>[plain]).run(<String, String>{path: 'x'});
        expect(plain.prepared, isEmpty);
        expect(plain.checked, isEmpty);
      },
    );

    test('an active crossFile rule is prepared with the appliesTo pool, not narrowed by reportsOn', () {
      final _Spy cross = _Spy('smriti/cross', crossFile: true)
        ..reportsOnFn = (String p) => p == path;
      LintEngine(<LintRule>[cross]).run(
        <String, String>{path: 'target'},
        workspace: () => <String, String>{
          path: 'ws',
          'packages/b/lib/b.dart': 'ws-b',
          'apps/x.dart': 'skip',
        },
      );
      expect(cross.prepared.single, <String, String>{
        path: 'target',
        'packages/b/lib/b.dart': 'ws-b',
      });
      expect(cross.checked, <String>[path]);
    });

    test('reportsOn false for one target skips only that check', () {
      final _Spy rule = _Spy('smriti/r')
        ..reportsOnFn = (String p) => p != 'packages/b.dart';
      LintEngine(<LintRule>[rule])
          .run(<String, String>{'packages/a.dart': '', 'packages/b.dart': ''});
      expect(rule.checked, <String>['packages/a.dart']);
    });

    test('mayReport false for a target skips check for that target only', () {
      final _Spy rule = _Spy('smriti/r', emit: <String>['m'])
        ..mayReportFn = (String p, String s) => s.contains('go');
      final List<LintViolation> v = LintEngine(<LintRule>[rule]).run(
        <String, String>{'packages/a.dart': 'stop', 'packages/b.dart': 'go'},
      );
      expect(rule.checked, <String>['packages/b.dart']);
      expect(v.map((LintViolation x) => x.path), <String>['packages/b.dart']);
    });

    test('mayReport receives the target path and source', () {
      final List<(String, String)> seen = <(String, String)>[];
      final _Spy rule = _Spy('smriti/r')
        ..mayReportFn = (String p, String s) {
          seen.add((p, s));
          return true;
        };
      LintEngine(<LintRule>[rule]).run(<String, String>{path: 'src'});
      expect(seen.first, (path, 'src'));
    });

    test(
      'a gated-off rule is not consulted for a target it does not apply to',
      () {
        final List<String> asked = <String>[];
        final _Spy rule = _Spy('smriti/r')
          ..reportsOnFn = (String p) {
            asked.add(p);
            return true;
          };
        LintEngine(<LintRule>[rule]).run(<String, String>{'apps/x.dart': ''});
        expect(asked, isEmpty);
      },
    );

    test('no unit is parsed when every applicable needsUnit rule has mayReport false', () {
      final _Spy ast = _Spy('smriti/ast', needsUnit: true)
        ..mayReportFn = (_, _) => false;
      final _Spy plain = _Spy('smriti/plain');
      LintEngine(<LintRule>[ast, plain])
          .run(<String, String>{path: 'class A {}'});
      expect(ast.checked, isEmpty);
      expect(plain.units, <void>[null]);
    });

    test(
      'a unit is parsed for a non-unit rule when one needsUnit rule passes',
      () {
        final _Spy ast = _Spy('smriti/ast', needsUnit: true);
        final _Spy plain = _Spy('smriti/plain');
        LintEngine(<LintRule>[ast, plain])
            .run(<String, String>{path: 'class A {}'});
        expect(plain.units.single, isNotNull);
        expect(ast.units.single!.declarations, hasLength(1));
      },
    );

    test('a lint-allow for a rule gated off for the file reports that it silences nothing', () {
      final _Spy rule = _Spy('smriti/r', emit: <String>['m'])
        ..mayReportFn = (_, _) => false;
      final List<LintViolation> v = LintEngine(<LintRule>[rule])
          .run(<String, String>{path: '// lint-allow: smriti/r — why\nx\n'});
      expect(v.map((LintViolation x) => x.message), <String>[
        'silences nothing: no smriti/r violation on line 2',
      ]);
    });

    test('checks still run in registration order among gated rules', () {
      final List<String> order = <String>[];
      final _Spy a = _Spy('smriti/a', emit: <String>['m']);
      final _Spy b = _Spy('smriti/b', emit: <String>['m'])
        ..reportsOnFn = (_) => false;
      final _Spy c = _Spy('smriti/c', emit: <String>['m']);
      final List<LintViolation> v = LintEngine(<LintRule>[c, b, a])
          .run(<String, String>{path: 'x'});
      order.addAll(v.map((LintViolation x) => x.rule));
      expect(order, <String>['smriti/a', 'smriti/c']);
    });
  });

  group('resolve gating', () {
    test(
      'a crossFile rule that cannot report on any target is not resolved',
      () async {
        final _Resolving r = _Resolving()
          ..mayReportFn = (String _, String source) => source.contains('any');
        await LintEngine(<LintRule>[r])
            .resolve('/', <String, String>{path: 'x'});
        expect(r.resolved, 0);
        await LintEngine(<LintRule>[r])
            .resolve('/', <String, String>{path: 'any'});
        expect(r.resolved, 1);
      },
    );

    test('a crossFile rule whose reportsOn is false is not resolved', () async {
      final _Resolving r = _Resolving()..reportsOnFn = (_) => false;
      await LintEngine(<LintRule>[r]).resolve('/', <String, String>{path: 'x'});
      expect(r.resolved, 0);
    });
  });

  test('defaultLintRules reads the UI config through the given HostFiles', () {
    final Directory host = Directory.systemTemp.createTempSync('lint_files');
    addTearDown(() => host.deleteSync(recursive: true));
    final HostConfig config = HostConfig.parse(
      kFixtureHostYaml,
      root: host.path,
    );
    final _RecordingFiles files = _RecordingFiles();

    final LintRule rule = defaultLintRules(
      config: config,
      files: files,
    ).whereType<SpacingTokenRule>().single;

    expect(
      files.paths,
      contains(p.join(host.path, kFixtureHost.lint.uiConfig!.file)),
    );
    expect(rule, isA<SpacingTokenRule>());
  });

  test('defaultLintRules gives the given HostFiles to every file-reading '
      'rule', () {
    final Directory host = Directory.systemTemp.createTempSync('lint_files');
    addTearDown(() => host.deleteSync(recursive: true));
    final HostConfig config = HostConfig.parse(
      kFixtureHostYaml,
      root: host.path,
    );
    final _RecordingFiles files = _RecordingFiles();

    final List<LintRule> rules = defaultLintRules(config: config, files: files);

    expect(rules.whereType<AgentsSymbolsRule>().single.files, same(files));
    expect(rules.whereType<StaleCodegenRule>().single.files, same(files));
  });
}
