import 'package:agentctl/src/plan/domain/lessons/postcondition_bullets_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

void main() {
  Step stepWith(List<String> bullets, {String? extraSection}) {
    final String source =
        '---\nid: 01-01\npackages: [p]\nfiles:\n  - packages/p/lib/a.dart\n'
        '---\n# 01-01\n\n## Do\n\n'
        '${bullets.map((String b) => '- $b\n').join()}'
        "${extraSection ?? ''}\n## Don't\n\n- y\n";
    return Step.parse('docs/specs/topic/chains/01-a/01-01-a.md', source);
  }

  group('postcondition bullets', () {
    test('a Delete bullet warns that no gate checks it', () {
      final List<String> warnings = postconditionBulletWarnings(
        stepWith(<String>['Delete `lib/old.dart`']),
      );
      expect(
        warnings,
        orderedEquals(<dynamic>[
          allOf(
            contains('docs/specs/topic/chains/01-a/01-01-a.md: '),
            contains('is a postcondition no gate checks'),
            contains('Delete `lib/old.dart`'),
          ),
        ]),
      );
    });

    test('a Move bullet warns', () {
      expect(
        postconditionBulletWarnings(stepWith(<String>['Move `a` to `b`'])),
        orderedEquals(<dynamic>[contains('is a postcondition no gate checks')]),
      );
    });

    test('an Export bullet warns', () {
      expect(
        postconditionBulletWarnings(stepWith(<String>['Export `Foo`'])),
        orderedEquals(<dynamic>[contains('is a postcondition no gate checks')]),
      );
    });

    test('each matching bullet warns once and others stay silent', () {
      expect(
        postconditionBulletWarnings(
          stepWith(<String>['Delete `a`', 'Add `b`', 'Move `c`']),
        ),
        hasLength(2),
      );
    });

    test('a bullet that merely mentions the verb mid-sentence is fine', () {
      expect(
        postconditionBulletWarnings(
          stepWith(<String>['Add a helper that can delete rows']),
        ),
        isEmpty,
      );
    });

    test('the verb match is case-sensitive and whole-word', () {
      expect(
        postconditionBulletWarnings(
          stepWith(<String>['delete `a`', 'Deleted entries are skipped']),
        ),
        isEmpty,
      );
    });

    test('a step without a Do section has no warnings', () {
      final Step step = Step.parse(
        'docs/specs/topic/chains/01-a/01-01-a.md',
        '---\nid: 01-01\npackages: [p]\n---\n# 01-01\n',
      );
      expect(postconditionBulletWarnings(step), isEmpty);
    });
  });
}
