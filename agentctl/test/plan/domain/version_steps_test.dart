import 'package:agentctl/src/plan/domain/version_steps.dart';
import 'package:test/test.dart';

void main() {
  test('isNextCore accepts the next patch, minor and major of 0.1.0 (A13)', () {
    expect(isNextCore('0.1.0', '0.1.1'), isTrue);
    expect(isNextCore('0.1.0', '0.2.0'), isTrue);
    expect(isNextCore('0.1.0', '1.0.0'), isTrue);
  });

  test('isNextCore rejects a skipped minor, the same version, a lower one '
      'and a same-patch minor (A13)', () {
    expect(isNextCore('0.1.0', '0.3.0'), isFalse);
    expect(isNextCore('0.1.0', '0.1.0'), isFalse);
    expect(isNextCore('0.1.0', '0.0.9'), isFalse);
    expect(isNextCore('0.1.1', '0.2.1'), isFalse);
  });

  test('isNextBuild accepts 0.5.9+0 to 0.5.10+1 and rejects +0 and a '
      'dropped build (A14)', () {
    expect(isNextBuild('0.5.9+0', '0.5.10+1'), isTrue);
    expect(isNextBuild('0.5.9+0', '0.5.10+0'), isFalse);
    expect(isNextBuild('0.5.9+0', '0.5.10'), isFalse);
  });

  test('isNextBuild rejects a build number on a version that had none '
      '(A14)', () {
    expect(isNextBuild('0.1.0', '0.2.0'), isTrue);
    expect(isNextBuild('0.1.0', '0.2.0+1'), isFalse);
  });

  test('isVersion accepts 0.2.0 and 0.5.10+1 only in their form and rejects '
      '0.2, v1.0.0 and 1.0.0-dev (A13)', () {
    expect(isVersion('0.2.0', build: false), isTrue);
    expect(isVersion('0.2.0', build: true), isFalse);
    expect(isVersion('0.5.10+1', build: true), isTrue);
    expect(isVersion('0.5.10+1', build: false), isFalse);
    expect(isVersion('0.2', build: false), isFalse);
    expect(isVersion('v1.0.0', build: false), isFalse);
    expect(isVersion('1.0.0-dev', build: false), isFalse);
  });

  test(
    'isNextCore rejects a major step with a non-zero minor or patch (A13)',
    () {
      expect(isNextCore('0.1.0', '1.1.0'), isFalse);
      expect(isNextCore('0.1.0', '1.0.1'), isFalse);
    },
  );

  test('isNextCore ignores the build number and crosses 0.9 to 0.10 (A13)', () {
    expect(isNextCore('0.1.0+3', '0.1.1+0'), isTrue);
    expect(isNextCore('0.1.0+0', '0.1.0+1'), isFalse);
    expect(isNextCore('0.9.0', '0.10.0'), isTrue);
    expect(isNextCore('0.1.0', '0.2.0+1'), isTrue);
  });

  test('isNextCore rejects a malformed version on either side (A13)', () {
    expect(isNextCore('0.1', '0.2.0'), isFalse);
    expect(isNextCore('0.1.0', 'v0.2.0'), isFalse);
  });

  test('isNextBuild accepts a build step from 9 to 10 whatever the core, and '
      'rejects a skipped build (A14)', () {
    expect(isNextBuild('0.5.9+9', '0.5.10+10'), isTrue);
    expect(isNextBuild('0.5.9+9', '0.5.10+11'), isFalse);
    expect(isNextBuild('0.5.9+0', '0.6.0+1'), isTrue);
  });

  test('isNextBuild rejects a malformed version on either side (A14)', () {
    expect(isNextBuild('0.5.9+0', '0.5.10+1x'), isFalse);
    expect(isNextBuild('0.5.9+0', '0.5.10+1+2'), isFalse);
  });

  test('isVersion rejects a part too big for 64 bits instead of throwing '
      '(bug 6)', () {
    expect(isVersion('99999999999999999999.0.0', build: false), isFalse);
    expect(isVersion('0.99999999999999999999.0', build: false), isFalse);
    expect(isVersion('0.5.10+99999999999999999999', build: true), isFalse);
  });

  test('isNextCore and isNextBuild answer false for a part too big for 64 '
      'bits instead of throwing (bug 6)', () {
    expect(isNextCore('0.1.0', '99999999999999999999.0.0'), isFalse);
    expect(isNextCore('99999999999999999999.0.0', '0.1.0'), isFalse);
    expect(isNextBuild('0.5.9+0', '0.5.10+99999999999999999999'), isFalse);
    expect(isNextBuild('0.5.9+99999999999999999999', '0.5.10+1'), isFalse);
  });

  test('isVersion still accepts the largest 64-bit part (bug 6 guard)', () {
    expect(isVersion('9223372036854775807.0.0', build: false), isTrue);
    expect(isVersion('0.5.10+9223372036854775807', build: true), isTrue);
  });
}
