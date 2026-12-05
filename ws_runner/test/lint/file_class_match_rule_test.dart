import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  List<String> run(String path, String src) =>
      violationMessages(FileClassMatchRule(), src, path: path);

  test('passes a file named after one of its public types', () {
    expect(
      run(
        'packages/a/lib/src/deck_page.dart',
        'class _A {}\nclass DeckPage {}\n',
      ),
      isEmpty,
    );
    expect(
      run('packages/a/lib/src/http_client.dart', 'class HTTPClient {}\n'),
      isEmpty,
    );
  });

  test('flags a mismatch at the first public type', () {
    expect(
      run(
        'packages/a/lib/src/deck.dart',
        'typedef X = int;\nenum DeckKindEnum { a }\n',
      ),
      <String>[
        '2 name the file after its public type: rename it to deck_kind_enum.dart, or rename DeckKindEnum',
      ],
    );
  });

  test('accepts reordered words and an interaction named after its stem', () {
    expect(
      run(
        'packages/a/lib/src/export_file_system_io.dart',
        'class IoExportFileSystem {}\n',
      ),
      isEmpty,
    );
    expect(
      run(
        'packages/a/lib/src/presentation/interactions/go_back.dart',
        'class GoBackIntent extends Intent {}\n',
      ),
      isEmpty,
    );
  });

  test('skips part files, types-free files, fixed names and barrels', () {
    expect(
      run('packages/a/lib/src/x.dart', "part of 'y.dart';\nclass Z {}\n"),
      isEmpty,
    );
    expect(run('packages/a/lib/src/x.dart', 'void f() {}\n'), isEmpty);
    final FileClassMatchRule r = FileClassMatchRule();
    expect(r.appliesTo('packages/a/lib/src/b/bloc.dart'), isFalse);
    expect(r.appliesTo('packages/a/lib/a.dart'), isFalse);
    expect(r.appliesTo('packages/a/lib/src/a.dart'), isTrue);
  });

  test('snakeCase splits words and acronyms', () {
    expect(snakeCase('DeckPage'), 'deck_page');
    expect(snakeCase('HTTPClient'), 'http_client');
    expect(snakeCase('Fsrs5Scheduler'), 'fsrs5_scheduler');
  });
}
