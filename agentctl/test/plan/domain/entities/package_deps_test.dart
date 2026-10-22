import 'package:agentctl/src/plan/domain/entities/package_deps.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:test/test.dart';

Step step(String yaml) =>
    Step.parse('docs/specs/t/chains/01-a/01-01-a.md', '---\n$yaml\n---\n');

void main() {
  group('step deps and versions', () {
    test(
      "a one-package step's scalar version: is keyed by its package (A13)",
      () {
        final s = step('packages: [demo]\nversion: 0.2.0');
        expect(s.versions, {'demo': '0.2.0'});
      },
    );

    test("a multi-package step's version: map is read per package (A17)", () {
      final s = step(
        'packages: [design, core]\nversion: {design: 7.16.0, core: 2.9.0}',
      );
      expect(s.versions, {'design': '7.16.0', 'core': '2.9.0'});
    });

    test("a one-package step's deps: add and remove lists are keyed by its package (A1)", () {
      final s = step('packages: [demo]\ndeps: {add: [a:^1.0.0], remove: [b]}');
      expect(s.deps, {
        'demo': const PackageDeps(add: ['a:^1.0.0'], remove: ['b']),
      });
      expect(s.declaresDeps, isTrue);
    });

    test("a multi-package step's deps: map is read per package (A17)", () {
      final s = step(
        'packages: [design, core]\ndeps: {design: {add: [a:^1.0.0]}}',
      );
      expect(s.deps, {
        'design': const PackageDeps(add: ['a:^1.0.0']),
      });
      expect(s.declaresDeps, isTrue);
    });

    test('a step with neither key declares nothing (A4)', () {
      final s = step('packages: [demo]');
      expect(s.versions, isEmpty);
      expect(s.deps, isEmpty);
      expect(s.declaresDeps, isFalse);
    });

    test(
      'a scalar version: on a multi-package step reads as no versions (A17)',
      () {
        final s = step('packages: [design, core]\nversion: 1.0.0');
        expect(s.versions, isEmpty);
      },
    );
  });
}
