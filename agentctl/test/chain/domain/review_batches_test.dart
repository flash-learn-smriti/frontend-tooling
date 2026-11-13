import 'package:agentctl/src/chain/domain/review_batches.dart';
import 'package:test/test.dart';

void main() {
  group('review batches', () {
    test('keep a package whole when it fits and split one that does not', () {
      final batches = reviewBatches({
        'packages/a/lib/x.dart': 10,
        'packages/a/test/x_test.dart': 15,
        'packages/b/lib/y.dart': 20,
        'packages/c/lib/1.dart': 30,
        'packages/c/lib/2.dart': 30,
        'docs/x.md': 5,
      }, limit: 50);
      expect(batches, [
        [
          'docs/x.md',
          'packages/a/lib/x.dart',
          'packages/a/test/x_test.dart',
          'packages/b/lib/y.dart',
        ],
        ['packages/c/lib/1.dart'],
        ['packages/c/lib/2.dart'],
      ]);
    });

    test('a single file over the limit is a batch of its own', () {
      expect(reviewBatches({'packages/a/lib/big.dart': 99}, limit: 50), [
        ['packages/a/lib/big.dart'],
      ]);
      expect(reviewBatches({}, limit: 50), isEmpty);
    });
  });
}
