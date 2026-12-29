import 'package:agentctl/src/plan/domain/deps_rules.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:test/test.dart';

Step step(String yaml) =>
    Step.parse('docs/specs/t/chains/01-a/01-01-a.md', '---\n$yaml\n---\n');

const Set<String> kWorkspace = <String>{'design', 'fuzz_support'};

List<String> issues(String yaml) =>
    depsShapeIssues(step(yaml), workspacePackages: kWorkspace);

Matcher hasIssue(String text) => contains(contains(text));

void main() {
  group('deps shape rule', () {
    test('accepts collection:^1.19.0, dev:mocktail:^1.0.0, design and dev:fuzz_support (A10)', () {
      expect(
        issues('''
packages: [feature_deck]
version: 0.58.0
deps:
  add: ["collection:^1.19.0", "dev:mocktail:^1.0.0", "design", "dev:fuzz_support"]
  remove: [equatable]
'''),
        isEmpty,
      );
      expect(issues('packages: [feature_deck]'), isEmpty);
    });

    test('a package listed twice is still one package, so a list of deps is accepted', () {
      expect(
        issues('''
packages: [feature_deck, feature_deck]
version: 0.58.0
deps:
  add: ["collection:^1.19.0"]
'''),
        isEmpty,
      );
    });

    test('rejects path, git and hosted sources and the override: prefix, naming each entry (A10)', () {
      final List<String> found = issues('''
packages: [feature_deck]
deps:
  add:
    - "foo:{path: ../foo}"
    - "bar:{git: https://example.com/bar.git}"
    - "baz:{hosted: https://example.com}"
    - "override:qux:1.0.0"
''');
      expect(found, hasLength(4));
      for (final String entry in <String>[
        'foo:{path: ../foo}',
        'bar:{git: https://example.com/bar.git}',
        'baz:{hosted: https://example.com}',
        'override:qux:1.0.0',
      ]) {
        expect(
          found,
          hasIssue(
            'deps: "$entry" is not [dev:]name[:constraint] with a pub.dev '
            'version constraint',
          ),
        );
      }
    });

    test('rejects a pub.dev package without a constraint or with any, and a workspace package with one (A10)', () {
      final List<String> found = issues('''
packages: [feature_deck]
deps:
  add: ["collection", "dev:meta:any", "design:^7.0.0"]
''');
      expect(found, hasLength(3));
      expect(found, hasIssue('deps: collection needs a version constraint'));
      expect(found, hasIssue('deps: meta needs a version constraint'));
      expect(
        found,
        hasIssue('deps: design is a workspace package; name it bare'),
      );
    });

    test('rejects Flutter SDK packages and invalid names (A10)', () {
      final List<String> found = issues('''
packages: [feature_deck]
deps:
  add: ["flutter_test", "dev:integration_test", "Foo:^1.0.0"]
''');
      expect(found, hasLength(3));
      expect(found, hasIssue('deps: flutter_test is a Flutter SDK package'));
      expect(
        found,
        hasIssue('deps: integration_test is a Flutter SDK package'),
      );
      expect(
        found,
        hasIssue(
          'deps: "Foo:^1.0.0" is not [dev:]name[:constraint] with a pub.dev '
          'version constraint',
        ),
      );
    });

    test('accepts upgrade: entries beside add: and remove:, and keyed by package in a multi-package step (A2)', () {
      expect(
        issues('''
packages: [feature_deck]
deps:
  add: ["collection:^1.19.0"]
  remove: [equatable]
  upgrade: ["path:^1.9.0", "meta:>=1.15.0 <2.0.0"]
'''),
        isEmpty,
      );
      expect(
        issues('''
packages: [design, core]
version: {design: 7.16.0, core: 2.9.0}
deps:
  design:
    upgrade: ["path:^1.9.0"]
  core:
    upgrade: ["meta:^1.15.0"]
'''),
        isEmpty,
      );
    });

    test('rejects an upgrade entry with a dev: prefix, without a constraint, or with any (A2)', () {
      final List<String> found = issues('''
packages: [feature_deck]
deps:
  upgrade: ["dev:path:^1.9.0", "meta", "args:any"]
''');
      expect(found, hasLength(3));
      expect(
        found,
        hasIssue('deps: upgrade: takes no dev: prefix ("dev:path:^1.9.0")'),
      );
      expect(found, hasIssue('deps: upgrade: meta needs a version constraint'));
      expect(found, hasIssue('deps: upgrade: args needs a version constraint'));
    });

    test('rejects an upgrade entry with a non-pub.dev source, a Flutter SDK or a workspace package (A2)', () {
      final List<String> found = issues('''
packages: [feature_deck]
deps:
  upgrade: ["path:{git: x}", "flutter_test:^1.0.0", "design:^7.0.0"]
''');
      expect(found, hasLength(3));
      expect(
        found,
        hasIssue(
          'deps: upgrade: "path:{git: x}" is not name:constraint with a '
          'pub.dev version constraint',
        ),
      );
      expect(found, hasIssue('deps: flutter_test is a Flutter SDK package'));
      expect(found, hasIssue('deps: upgrade: design is a workspace package'));
    });

    test('rejects a name in both upgrade: and add:, and in both upgrade: and remove: (A2)', () {
      expect(
        issues('''
packages: [feature_deck]
deps:
  add: ["path:^1.9.0"]
  upgrade: ["path:^1.9.1"]
'''),
        hasIssue('deps: path is in both upgrade: and add:'),
      );
      expect(
        issues('''
packages: [feature_deck]
deps:
  remove: [path]
  upgrade: ["path:^1.9.1"]
'''),
        hasIssue('deps: path is in both upgrade: and remove:'),
      );
    });

    test('rejects another deps: key and a remove: entry with a constraint, naming upgrade: (A2)', () {
      final List<String> found = issues('''
packages: [feature_deck]
deps:
  pin: [collection]
  remove: ["equatable:^2.0.0"]
''');
      expect(found, hasLength(2));
      expect(
        found,
        hasIssue(
          'deps: only add:, remove: and upgrade: lists of strings (found pin)',
        ),
      );
      expect(
        found,
        hasIssue('deps: remove: takes bare package names ("equatable:^2.0.0")'),
      );
    });

    test('rejects a scalar version: or a top-level add: on a multi-package step (A17)', () {
      const String multi =
          'version: and deps: of a step with several packages are maps '
          'keyed by its packages';
      expect(
        issues('''
packages: [design, core]
version: 7.16.0
'''),
        hasIssue(multi),
      );
      expect(
        issues('''
packages: [design, core]
deps:
  add: ["collection:^1.19.0"]
'''),
        hasIssue(multi),
      );
      expect(
        issues('''
packages: [design, core]
version: {design: 7.16.0, core: 2.9.0}
deps:
  design:
    add: ["collection:^1.19.0"]
'''),
        isEmpty,
      );
    });

    test('a multi-package version: map naming a package outside packages: is misshapen', () {
      const String multi =
          'version: and deps: of a step with several packages are maps '
          'keyed by its packages';
      expect(
        issues('''
packages: [design, core]
version: {design: 7.16.0, ghost: 1.0.0}
'''),
        <String>[multi],
      );
    });

    test('a multi-package deps: that is not a map is misshapen', () {
      const String multi =
          'version: and deps: of a step with several packages are maps '
          'keyed by its packages';
      expect(
        issues('''
packages: [design, core]
deps: add
'''),
        <String>[multi],
      );
    });

    test('a multi-package deps: key outside packages: is misshapen but the other packages are still checked', () {
      expect(
        issues('''
packages: [design, core]
version: {design: 7.16.0, core: 2.9.0}
deps:
  ghost:
    add: ["collection:^1.19.0"]
  core:
    add: ["flutter_test"]
'''),
        <String>[
          'version: and deps: of a step with several packages are maps keyed by its packages',
          'deps: flutter_test is a Flutter SDK package',
        ],
      );
    });

    test(
      'the multi-package message comes first, ahead of the per-package issues',
      () {
        expect(
          issues('''
packages: [design, core]
version: 7.16.0
deps:
  design:
    add: ["collection"]
'''),
          <String>[
            'version: and deps: of a step with several packages are maps keyed by its packages',
            'deps: collection needs a version constraint',
          ],
        );
      },
    );

    test('a deps: value that is a scalar on a single package names the found key as deps', () {
      expect(issues('packages: [feature_deck]\ndeps: nope\n'), <String>[
        'deps: only add:, remove: and upgrade: lists of strings (found deps)',
      ]);
    });

    test('a list item that is not a string makes its whole key one issue', () {
      expect(
        issues('''
packages: [feature_deck]
deps:
  add: [1, "collection:^1.19.0"]
'''),
        <String>[
          'deps: only add:, remove: and upgrade: lists of strings (found add)',
        ],
      );
    });

    test('a scalar under add: is one issue naming add', () {
      expect(
        issues('''
packages: [feature_deck]
deps:
  add: design
'''),
        <String>[
          'deps: only add:, remove: and upgrade: lists of strings (found add)',
        ],
      );
    });

    test('a non-string upgrade: item is one issue naming upgrade', () {
      expect(
        issues('''
packages: [feature_deck]
deps:
  upgrade: ["path:^1.9.0", 3]
'''),
        <String>[
          'deps: only add:, remove: and upgrade: lists of strings (found upgrade)',
        ],
      );
    });

    test('remove: takes names that start with a letter or underscore, and rejects others one by one', () {
      expect(
        issues('''
packages: [feature_deck]
deps:
  remove: [_x, a1_b, Equatable, 9lives]
'''),
        <String>[
          'deps: remove: takes bare package names ("Equatable")',
          'deps: remove: takes bare package names ("9lives")',
        ],
      );
    });

    test('a name in both add: and remove: with upgrade: is reported for add first, then remove', () {
      expect(
        issues('''
packages: [feature_deck]
deps:
  add: ["path:^1.9.0"]
  remove: [path]
  upgrade: ["path:^1.9.1"]
'''),
        <String>[
          'deps: path is in both upgrade: and add:',
          'deps: path is in both upgrade: and remove:',
        ],
      );
    });

    test(
      'an add: entry with a dev: prefix still clashes with upgrade: by name',
      () {
        expect(
          issues('''
packages: [feature_deck]
deps:
  add: ["dev:meta:^1.0.0"]
  upgrade: ["meta:^1.15.0"]
'''),
          <String>['deps: meta is in both upgrade: and add:'],
        );
      },
    );

    test('a bare upgrade: name that is also in remove: reports the missing constraint, then the clash', () {
      expect(
        issues('''
packages: [feature_deck]
deps:
  remove: [meta]
  upgrade: [meta]
'''),
        <String>[
          'deps: upgrade: meta needs a version constraint',
          'deps: meta is in both upgrade: and remove:',
        ],
      );
    });
  });
}
