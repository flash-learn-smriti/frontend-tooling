import 'package:agentctl/src/plan/domain/version_constraints.dart';
import 'package:test/test.dart';

void main() {
  group('sameConstraint', () {
    test('a caret constraint equals its range, for 1.x and for 0.x (A3)', () {
      expect(sameConstraint('^1.9.0', '>=1.9.0 <2.0.0'), isTrue);
      expect(sameConstraint('^0.3.0', '>=0.3.0 <0.4.0'), isTrue);
    });

    test('an exact version equals the closed range around it (A3)', () {
      expect(sameConstraint('1.9.0', '>=1.9.0 <=1.9.0'), isTrue);
    });

    test('constraints allowing different versions differ (A3)', () {
      expect(sameConstraint('^1.9.0', '^1.9.1'), isFalse);
      expect(sameConstraint('^1.9.0', '1.9.0'), isFalse);
    });

    test('text pub_semver cannot parse is compared trimmed (A3)', () {
      expect(sameConstraint(' ^x ', '^x'), isTrue);
      expect(sameConstraint('^x', '^y'), isFalse);
    });
  });
}
