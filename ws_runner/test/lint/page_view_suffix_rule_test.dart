import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String page = 'packages/a/lib/src/presentation/pages/deck_page.dart';
  const String view =
      'packages/a/lib/src/presentation/widgets/views/x/deck_view.dart';
  const String src =
      'class DeckPage extends StatelessWidget {}\n'
      'class DeckView extends StatefulWidget {}\n'
      'class _Body extends StatelessWidget {}\n'
      'class Helper {}\n';

  test('a public widget in pages/ ends in Page', () {
    expect(violationLines(PageViewSuffixRule(), src, path: page), <int>[2]);
  });

  test('a public widget under a views/ directory ends in View', () {
    expect(violationLines(PageViewSuffixRule(), src, path: view), <int>[1]);
  });

  test('applies to pages and views only', () {
    expect(
      PageViewSuffixRule().appliesTo(
        'packages/a/lib/src/presentation/widgets/buttons/b.dart',
      ),
      isFalse,
    );
  });
}
