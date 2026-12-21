import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/stack.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:test/test.dart';

void main() {
  const String url = 'https://pr/1';

  test('stackBase stacks on a ready previous chain (A9)', () {
    final ({String baseRef, String prBase}) base = stackBase(
      't',
      '02',
      const PullRequest(1, url, 'OPEN'),
    );
    expect(base.baseRef, 'origin/feat-t--01');
    expect(base.prBase, 'feat-t--01');
  });

  test(
    'stackBase uses the feature branch once the previous chain is merged',
    () {
      final ({String baseRef, String prBase}) base = stackBase(
        't',
        '02',
        const PullRequest(1, url, 'MERGED'),
      );
      expect(base.baseRef, 'origin/feat-t');
      expect(base.prBase, 'feat-t');
    },
  );

  test('stackBase refuses a draft previous chain with its URL (A10)', () {
    expect(
      () => stackBase(
        't',
        '02',
        const PullRequest(1, url, 'OPEN', isDraft: true),
      ),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(contains('chain 01 is not ready yet'), contains(url)),
        ),
      ),
    );
  });

  test('stackBase refuses a previous chain closed without merging (A13)', () {
    expect(
      () => stackBase('t', '02', const PullRequest(1, url, 'CLOSED')),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          allOf(contains('chain 01 was closed without merging'), contains(url)),
        ),
      ),
    );
  });

  test('stackBase names a missing previous PR', () {
    expect(
      () => stackBase('t', '02', null),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          contains('chain 01 has no PR yet'),
        ),
      ),
    );
  });
}
