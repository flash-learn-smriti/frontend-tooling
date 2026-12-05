import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

String _pubspec(
  String name,
  List<String> deps, {
  List<String> dev = const <String>[],
}) {
  final StringBuffer b = StringBuffer(
    'name: $name\nversion: 1.0.0\ndependencies:\n',
  );
  for (final String d in deps) {
    b.writeln('  $d: ^1.0.0');
  }
  if (dev.isNotEmpty) {
    b.writeln('dev_dependencies:');
    for (final String d in dev) {
      b.writeln('  $d: ^1.0.0');
    }
  }
  return '$b';
}

Map<String, String> _workspace({
  required String agents,
  List<String> deps = const <String>[],
  List<String> dev = const <String>[],
  String path = 'packages/feature_a/AGENTS.md',
}) => <String, String>{
  'packages/feature_a/pubspec.yaml': _pubspec('feature_a', deps, dev: dev),
  'packages/design/pubspec.yaml': _pubspec('design', <String>[]),
  'packages/infra/pubspec.yaml': _pubspec('infra', <String>[]),
  'apps/smriti/pubspec.yaml': _pubspec('smriti', <String>['design']),
  path: agents,
};

List<String> _run(Map<String, String> sources) => <String>[
  for (final LintViolation v in LintEngine(<LintRule>[
    AgentsDepsRule(),
  ]).run(sources))
    '${v.path}:${v.line} ${v.message}',
];

void main() {
  test('has the id and a guide path', () {
    final AgentsDepsRule rule = AgentsDepsRule();
    expect(rule.id, 'smriti/agents-deps');
    expect(rule.guide, 'docs/guides/architecture.md#Lint rules');
    expect(rule.crossFile, isTrue);
  });

  group('matching Deps line', () {
    test('passes when the Deps line equals the workspace deps', () {
      expect(
        _run(
          _workspace(
            agents: '# A\n\nDeps: `design`, `infra`\n',
            deps: <String>['design', 'infra'],
          ),
        ),
        isEmpty,
      );
    });

    test('ignores order and repeated tokens', () {
      expect(
        _run(
          _workspace(
            agents: '# A\nDeps: `infra`, `design`, `infra`\n',
            deps: <String>['design', 'infra'],
          ),
        ),
        isEmpty,
      );
    });

    test('ignores backticked names that are not workspace members', () {
      expect(
        _run(
          _workspace(
            agents: 'Deps: `design`, `fl_chart`, `drift`\n',
            deps: <String>['design', 'fl_chart', 'drift'],
          ),
        ),
        isEmpty,
      );
    });

    test('ignores non-workspace dependencies without a Deps line', () {
      expect(
        _run(_workspace(agents: '# A\n', deps: <String>['fl_chart'])),
        isEmpty,
      );
    });

    test('accepts bullet, bold and colon variants', () {
      for (final String line in <String>[
        '- Deps: `design`',
        '* Deps: `design`',
        '**Deps:** `design`',
        '- **Deps**: `design`',
        '  Deps `design`',
      ]) {
        expect(
          _run(_workspace(agents: '# A\n$line\n', deps: <String>['design'])),
          isEmpty,
          reason: line,
        );
      }
    });

    test('uses only the first Deps line', () {
      expect(
        _run(
          _workspace(
            agents: 'Deps: `design`\nDeps: `infra`\n',
            deps: <String>['design'],
          ),
        ),
        isEmpty,
      );
    });

    test('passes a package with no workspace deps and no Deps line', () {
      expect(_run(_workspace(agents: '# A\n')), isEmpty);
    });

    test('passes an empty Deps line when there are no workspace deps', () {
      expect(_run(_workspace(agents: '# A\nDeps: none\n')), isEmpty);
    });
  });

  group('mismatches', () {
    test('flags a listed name that is not a dependency', () {
      expect(
        _run(
          _workspace(
            agents: '# A\n\nDeps: `design`, `infra`\n',
            deps: <String>['design'],
          ),
        ),
        <String>[
          'packages/feature_a/AGENTS.md:3 Deps: lists infra which is not a dependency in pubspec.yaml',
        ],
      );
    });

    test('flags a dependency missing from the line', () {
      expect(
        _run(
          _workspace(
            agents: '# A\nDeps: `design`\n',
            deps: <String>['design', 'infra'],
          ),
        ),
        <String>[
          'packages/feature_a/AGENTS.md:2 Deps: is missing infra from pubspec.yaml',
        ],
      );
    });

    test('reports both an extra and a missing name', () {
      expect(
        _run(_workspace(agents: 'Deps: `infra`\n', deps: <String>['design'])),
        equals(<String>[
          'packages/feature_a/AGENTS.md:1 Deps: lists infra which is not a dependency in pubspec.yaml',
          'packages/feature_a/AGENTS.md:1 Deps: is missing design from pubspec.yaml',
        ]),
      );
    });

    test('a dev dependency does not count as a dependency', () {
      expect(
        _run(_workspace(agents: 'Deps: `design`\n', dev: <String>['design'])),
        <String>[
          'packages/feature_a/AGENTS.md:1 Deps: lists design which is not a dependency in pubspec.yaml',
        ],
      );
    });

    test('a listed dev dependency is flagged, a real dependency passes', () {
      expect(
        _run(
          _workspace(
            agents: 'Deps: `infra`\n',
            deps: <String>['infra'],
            dev: <String>['design'],
          ),
        ),
        isEmpty,
      );
    });

    test('flags a missing Deps line at line 1 with sorted names', () {
      expect(
        _run(
          _workspace(
            agents: '# A\n\nbody\n',
            deps: <String>['infra', 'design'],
          ),
        ),
        <String>[
          'packages/feature_a/AGENTS.md:1 add a Deps: line listing design, infra',
        ],
      );
    });

    test('flags a missing Deps line for a single dependency', () {
      expect(
        _run(_workspace(agents: '# A\n', deps: <String>['design'])),
        <String>[
          'packages/feature_a/AGENTS.md:1 add a Deps: line listing design',
        ],
      );
    });
  });

  group('scope', () {
    test('does not check an app AGENTS.md', () {
      expect(
        _run(<String, String>{
          'apps/smriti/pubspec.yaml': _pubspec('smriti', <String>['design']),
          'packages/design/pubspec.yaml': _pubspec('design', <String>[]),
          'apps/smriti/AGENTS.md': '# App\n',
        }),
        isEmpty,
      );
    });

    test('does not check a tool AGENTS.md', () {
      expect(
        _run(<String, String>{
          'tool/ws_runner/pubspec.yaml': _pubspec('ws_runner', <String>[
            'design',
          ]),
          'packages/design/pubspec.yaml': _pubspec('design', <String>[]),
          'tool/ws_runner/AGENTS.md': '# Tool\n',
        }),
        isEmpty,
      );
    });

    test('does not check a nested AGENTS.md under a package', () {
      expect(
        _run(<String, String>{
          ..._workspace(agents: 'Deps: `design`\n', deps: <String>['design']),
          'packages/feature_a/lib/AGENTS.md': '# nested\n',
        }),
        isEmpty,
      );
    });

    test('skips a package whose AGENTS.md has no pubspec beside it', () {
      expect(
        _run(<String, String>{
          'packages/design/pubspec.yaml': _pubspec('design', <String>[]),
          'packages/orphan/AGENTS.md': '# nothing\n',
        }),
        isEmpty,
      );
    });

    test('checks each package independently', () {
      expect(
        _run(<String, String>{
          ..._workspace(agents: 'Deps: `design`\n', deps: <String>['design']),
          'packages/feature_b/pubspec.yaml': _pubspec('feature_b', <String>[
            'infra',
          ]),
          'packages/feature_b/AGENTS.md': 'Deps: `design`\n',
        }),
        equals(<String>[
          'packages/feature_b/AGENTS.md:1 Deps: lists design which is not a dependency in pubspec.yaml',
          'packages/feature_b/AGENTS.md:1 Deps: is missing infra from pubspec.yaml',
        ]),
      );
    });
  });

  test('violation carries the rule id and guide', () {
    final List<LintViolation> v = LintEngine(<LintRule>[AgentsDepsRule()])
        .run(_workspace(agents: '# A\n', deps: <String>['design']));
    expect(v.single.rule, 'smriti/agents-deps');
    expect(v.single.guide, AgentsDepsRule().guide);
  });

  group('pinned behaviour', () {
    test('a Deps line with no matching deps is flagged per name', () {
      expect(
        _run(
          _workspace(agents: '# A\nDeps: `design`\n', deps: <String>['infra']),
        ),
        <String>[
          'packages/feature_a/AGENTS.md:2 Deps: lists design which is not a dependency in pubspec.yaml',
          'packages/feature_a/AGENTS.md:2 Deps: is missing infra from pubspec.yaml',
        ],
      );
    });

    test('no Deps line with workspace deps is flagged at line 1', () {
      expect(
        _run(_workspace(agents: '# A\n', deps: <String>['design', 'infra'])),
        <String>[
          'packages/feature_a/AGENTS.md:1 add a Deps: line listing design, infra',
        ],
      );
    });

    test('an AGENTS.md whose pubspec is not in the pool reports nothing', () {
      expect(
        _run(<String, String>{
          'packages/design/pubspec.yaml': _pubspec('design', <String>[]),
          'packages/feature_a/AGENTS.md': '# A\n',
        }),
        isEmpty,
      );
    });

    test('a pubspec that is not a map reports nothing', () {
      expect(
        _run(<String, String>{
          'packages/feature_a/pubspec.yaml': '- a\n- b\n',
          'packages/feature_a/AGENTS.md': '# A\n',
        }),
        isEmpty,
      );
    });

    test('two packages are each checked against their own pubspec', () {
      final Map<String, String> s = <String, String>{
        ..._workspace(agents: 'Deps: `design`\n', deps: <String>['design']),
        'packages/feature_b/pubspec.yaml': _pubspec('feature_b', <String>[
          'infra',
        ]),
        'packages/feature_b/AGENTS.md': 'Deps: `design`\n',
      };
      expect(_run(s), <String>[
        'packages/feature_b/AGENTS.md:1 Deps: lists design which is not a dependency in pubspec.yaml',
        'packages/feature_b/AGENTS.md:1 Deps: is missing infra from pubspec.yaml',
      ]);
    });
  });

  group('gating hooks (need LintRule.reportsOn)', () {
    test('reportsOn is true only for a packages AGENTS.md', () {
      final AgentsDepsRule r = AgentsDepsRule();
      expect(r.reportsOn('packages/a/AGENTS.md'), isTrue);
      expect(r.reportsOn('packages/a/lib/a.dart'), isFalse);
      expect(r.reportsOn('packages/a/pubspec.yaml'), isFalse);
      expect(r.reportsOn('apps/smriti/AGENTS.md'), isFalse);
    });

    test('a pubspec target is not checked and the workspace is unread', () {
      int calls = 0;
      final List<LintViolation> v = LintEngine(<LintRule>[AgentsDepsRule()])
          .run(
            <String, String>{
              'packages/feature_a/pubspec.yaml': _pubspec('feature_a', <String>[
                'design',
              ]),
            },
            workspace: () {
              calls++;
              return <String, String>{};
            },
          );
      expect(v, isEmpty);
      expect(calls, 0);
    });

    test('an AGENTS.md target still reads the workspace once', () {
      int calls = 0;
      LintEngine(<LintRule>[AgentsDepsRule()]).run(
        <String, String>{'packages/feature_a/AGENTS.md': '# A\n'},
        workspace: () {
          calls++;
          return <String, String>{};
        },
      );
      expect(calls, 1);
    });
  });
}
