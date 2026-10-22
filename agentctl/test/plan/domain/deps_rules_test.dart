import 'package:agentctl/src/plan/domain/deps_rules.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:test/test.dart';

Step step(String yaml) =>
    Step.parse('docs/specs/t/chains/01-a/01-01-a.md', '---\n$yaml\n---\n');

const workspace = {'design', 'fuzz_support'};

List<String> issues(String yaml) =>
    depsShapeIssues(step(yaml), workspacePackages: workspace);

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

    test('rejects path, git and hosted sources and the override: prefix, naming each entry (A10)', () {
      final found = issues('''
packages: [feature_deck]
deps:
  add:
    - "foo:{path: ../foo}"
    - "bar:{git: https://example.com/bar.git}"
    - "baz:{hosted: https://example.com}"
    - "override:qux:1.0.0"
''');
      expect(found, hasLength(4));
      for (final entry in [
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
      final found = issues('''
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
      final found = issues('''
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

    test('rejects another key under deps: and a remove: entry with a constraint (A10)', () {
      final found = issues('''
packages: [feature_deck]
deps:
  upgrade: [collection]
  remove: ["equatable:^2.0.0"]
''');
      expect(found, hasLength(2));
      expect(
        found,
        hasIssue(
          'deps: only add: and remove: lists of strings (found upgrade)',
        ),
      );
      expect(
        found,
        hasIssue('deps: remove: takes bare package names ("equatable:^2.0.0")'),
      );
    });

    test('rejects a scalar version: or a top-level add: on a multi-package step (A17)', () {
      const multi =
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
  });
}
