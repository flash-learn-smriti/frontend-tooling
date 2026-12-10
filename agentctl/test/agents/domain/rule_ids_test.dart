import 'package:agentctl/src/agents/domain/rule_ids.dart';
import 'package:test/test.dart';

void main() {
  group('shippedRuleIds', () {
    test('contains shipped lint, change and allow ids', () {
      expect(shippedRuleIds, contains('smriti/clock'));
      expect(shippedRuleIds, contains('smriti/version-bump'));
      expect(shippedRuleIds, contains('smriti/lint-allow'));
    });
  });

  group('isShippedRule', () {
    test('is true for a shipped rule id', () {
      expect(isShippedRule('smriti/clock'), isTrue);
    });

    test('is false for an unshipped smriti rule id', () {
      expect(isShippedRule('smriti/not-a-rule-yet'), isFalse);
    });

    test('is false for the judgment tag', () {
      expect(isShippedRule('judgment'), isFalse);
    });

    test('is false for an empty string', () {
      expect(isShippedRule(''), isFalse);
    });
  });

  group('isRuleTag', () {
    test('is true for a smriti/ prefixed id', () {
      expect(isRuleTag('smriti/x'), isTrue);
    });

    test('is false for the judgment tag', () {
      expect(isRuleTag('judgment'), isFalse);
    });

    test('is false for an empty string', () {
      expect(isRuleTag(''), isFalse);
    });
  });

  group('isProposedRule', () {
    test('is true for an unshipped smriti/ id', () {
      expect(isProposedRule('smriti/not-a-rule-yet'), isTrue);
    });

    test('is false for a shipped rule id', () {
      expect(isProposedRule('smriti/clock'), isFalse);
    });

    test('is false for the judgment tag', () {
      expect(isProposedRule('judgment'), isFalse);
    });

    test('is false for an empty string', () {
      expect(isProposedRule(''), isFalse);
    });
  });

  group('shippedRuleList', () {
    test('lists shipped ids sorted ascending and joined with ", "', () {
      expect(
        shippedRuleList().split(', '),
        equals(shippedRuleIds.toList()..sort()),
      );
    });
  });
}
