import 'package:agentctl/src/plan/domain/boundary_cover_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const String kDir = 'docs/specs/demo';
const String kChainA = '$kDir/chains/01-a';
const String kChainB = '$kDir/chains/02-b';
const String kStepA = '$kChainA/01-01-a.md';
const String kStepB = '$kChainA/01-02-b.md';
const String kStepC = '$kChainB/02-01-c.md';
const String kBoundary = 'packages/demo/test/boundary/deck_flow_test.dart';
const String kData = 'packages/demo/test/data/repo_test.dart';

Step _step(String path, String yaml) => Step(
  path: path,
  fields: Map<String, Object?>.from(loadYaml(yaml) as YamlMap),
  body: '',
  issues: <String>[],
);

Plan _plan(List<Chain> chains) =>
    Plan('demo', kDir, chains, <String>{}, <String>[]);

void main() {
  test('accepts a plan whose every example has a boundary case', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck", "deletes a card"]
covers:
  A1: ["opens the deck"]
  A2: ["deletes a card"]
'''),
      ]),
    ]);
    expect(boundaryCoverIssues(plan, <String>{'A1', 'A2'}), isEmpty);
  });

  test('flags a case name that cites an example', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck (A3)"]
covers:
  A3: ["opens the deck (A3)"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A3'}),
      equals(<String>[
        '$kStepA: case "opens the deck (A3)" cites (A3); list the id under covers: instead',
      ]),
    );
  });

  test('flags a covers id the spec does not declare', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck"]
covers:
  A9: ["opens the deck"]
  A1: ["opens the deck"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A1'}),
      equals(<String>[
        '$kStepA: covers: A9 is not an acceptance example of the spec',
      ]),
    );
  });

  test('flags a covers name that is no case of the step', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck"]
covers:
  A1: ["opens the sheet"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A1'}),
      equals(<String>[
        '$kStepA: covers: A1 names "opens the sheet", which is no case of a test/boundary/ file in this step\'s tests:',
      ]),
    );
  });

  test('flags a covers name proven only by an inner test', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck"]
  - file: packages/demo/test/data/repo_test.dart
    inner: retry backoff is invisible through the page
    cases: ["retries twice"]
covers:
  A1: ["retries twice"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A1'}),
      equals(<String>[
        '$kStepA: covers: A1 names "retries twice", which is no case of a test/boundary/ file in this step\'s tests:',
      ]),
    );
  });

  test('flags an example no step covers', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck"]
covers:
  A1: ["opens the deck"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A1', 'A2'}),
      equals(<String>[
        "$kDir: A2 has no boundary case; list one under a step's covers:",
      ]),
    );
  });

  test('orders uncovered examples numerically', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A10', 'A2'}),
      equals(<String>[
        "$kDir: A2 has no boundary case; list one under a step's covers:",
        "$kDir: A10 has no boundary case; list one under a step's covers:",
      ]),
    );
  });

  test('counts covers from any step of any chain', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepB, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck"]
covers:
  A1: ["opens the deck"]
'''),
      ]),
      Chain(2, kChainB, <Step>[
        _step(kStepC, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["deletes a card"]
covers:
  A2: ["deletes a card"]
'''),
      ]),
    ]);
    expect(boundaryCoverIssues(plan, <String>{'A1', 'A2'}), isEmpty);
  });

  test('accepts a case whose parentheses hold no example id', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck (see notes)", "opens the deck ()", "opens (ABCD1)", "opens (A1 and more)"]
covers:
  A1: ["opens the deck (see notes)"]
'''),
      ]),
    ]);
    expect(boundaryCoverIssues(plan, <String>{'A1'}), isEmpty);
  });

  test('flags a case that cites several ids in one group', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens (A1, A2)"]
covers:
  A1: ["opens (A1, A2)"]
  A2: ["opens (A1, A2)"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A1', 'A2'}),
      equals(<String>[
        '$kStepA: case "opens (A1, A2)" cites (A1, A2); list the id under covers: instead',
      ]),
    );
  });

  test('reports only the first id group of a case that cites two', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens (A1) and (A2)"]
covers:
  A1: ["opens (A1) and (A2)"]
  A2: ["opens (A1) and (A2)"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A1', 'A2'}),
      equals(<String>[
        '$kStepA: case "opens (A1) and (A2)" cites (A1); list the id under covers: instead',
      ]),
    );
  });

  test('flags a citing case in a test file that is not a boundary file', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/data/repo_test.dart
    cases: ["retries twice (B2)"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{}),
      equals(<String>[
        '$kStepA: case "retries twice (B2)" cites (B2); list the id under covers: instead',
      ]),
    );
  });

  test('treats a covers entry with no names as covered', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck"]
covers:
  A1: []
'''),
      ]),
    ]);
    expect(boundaryCoverIssues(plan, <String>{'A1'}), isEmpty);
  });

  test('does not count a file whose path only starts like a boundary file', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary_old/deck_flow_test.dart
    cases: ["opens the deck"]
covers:
  A1: ["opens the deck"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A1'}),
      equals(<String>[
        '$kStepA: covers: A1 names "opens the deck", which is no case of a test/boundary/ file in this step\'s tests:',
      ]),
    );
  });

  test("lists a step's case citations before its covers issues", () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck (A3)"]
covers:
  A9: ["opens the deck (A3)"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A3'}),
      equals(<String>[
        '$kStepA: case "opens the deck (A3)" cites (A3); list the id under covers: instead',
        '$kStepA: covers: A9 is not an acceptance example of the spec',
        "$kDir: A3 has no boundary case; list one under a step's covers:",
      ]),
    );
  });

  test('orders examples that share a number by their full id', () {
    final Plan plan = _plan(<Chain>[
      Chain(1, kChainA, <Step>[
        _step(kStepA, '''
tests:
  - file: packages/demo/test/boundary/deck_flow_test.dart
    cases: ["opens the deck"]
'''),
      ]),
    ]);
    expect(
      boundaryCoverIssues(plan, <String>{'A1a', 'A1'}),
      equals(<String>[
        "$kDir: A1 has no boundary case; list one under a step's covers:",
        "$kDir: A1a has no boundary case; list one under a step's covers:",
      ]),
    );
  });
}
