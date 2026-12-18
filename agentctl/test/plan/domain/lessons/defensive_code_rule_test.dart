import 'package:agentctl/src/plan/domain/lessons/defensive_code_rule.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

void main() {
  Step stepWith(List<String> bullets) {
    final String source =
        '---\nid: 01-01\npackages: [p]\n'
        "---\n# 01-01\n\n## Do\n\n${bullets.map((String b) => '- $b\n').join()}"
        "\n## Don't\n\n- y\n";
    return Step.parse('docs/specs/topic/chains/01-a/01-01-a.md', source);
  }

  group('defensive code rule', () {
    test('a plain bullet has no warning', () {
      expect(
        defensiveCodeWarnings(stepWith(<String>['Add `Foo.bar()`'])),
        isEmpty,
      );
    });

    test('an unreachable bullet is warned', () {
      expect(
        defensiveCodeWarnings(stepWith(<String>['Add an unreachable default'])),
        orderedEquals(<dynamic>[
          allOf(
            startsWith('docs/specs/topic/chains/01-a/01-01-a.md: '),
            contains('prescribes unreachable or defensive code'),
          ),
        ]),
      );
    });

    test('just in case, defensively and should never are each warned, '
        'case-insensitively', () {
      expect(
        defensiveCodeWarnings(
          stepWith(<String>[
            'Guard it JUST IN CASE',
            'Defensively copy the list',
            'It should never be null',
            'Fine bullet',
          ]),
        ),
        hasLength(3),
      );
    });

    test("can't happen and cannot happen are warned", () {
      expect(
        defensiveCodeWarnings(
          stepWith(<String>["This can't happen", 'This cannot happen']),
        ),
        hasLength(2),
      );
    });

    test('one bullet with two trigger phrases gives one warning', () {
      expect(
        defensiveCodeWarnings(
          stepWith(<String>['Defensive check for an unreachable branch']),
        ),
        hasLength(1),
      );
    });

    test('the warning quotes the bullet', () {
      expect(
        defensiveCodeWarnings(stepWith(<String>['Add unreachable throw'])),
        orderedEquals(<dynamic>[contains('Add unreachable throw')]),
      );
    });

    test('text outside the Do section is ignored', () {
      final Step step = Step.parse(
        'docs/specs/topic/chains/01-a/01-01-a.md',
        '---\nid: 01-01\npackages: [p]\n---\n# 01-01\n\n## Do\n\n- x\n\n'
            "## Don't\n\n- be defensive, unreachable\n",
      );
      expect(defensiveCodeWarnings(step), isEmpty);
    });
  });
}
