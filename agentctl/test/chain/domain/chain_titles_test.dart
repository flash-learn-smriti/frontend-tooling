import 'package:agentctl/src/chain/domain/chain_titles.dart';
import 'package:test/test.dart';

void main() {
  group('chain titles', () {
    test('feature issue number and chain issue titles', () {
      expect(
        featureIssueNumber('| **GitHub issue** | [#42](https://x/42) |'),
        42,
      );
      expect(featureIssueNumber('| **GitHub issue** | _none_ |'), isNull);
      expect(featureIssueNumber(''), isNull);
      expect(
        chainIssueTitle('t', '02', 'Home deck'),
        '[t] Chain 02: Home deck',
      );
    });
  });
}
