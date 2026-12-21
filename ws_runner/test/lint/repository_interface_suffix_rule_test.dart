import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/a/lib/src/domain/repositories/deck.dart';
  List<int> run(String src) =>
      violationLines(RepositoryInterfaceSuffixRule(), src, path: path);

  test('flags an abstract or interface contract without the suffix', () {
    expect(
      run(
        'abstract class DeckRepository {}\n'
        'interface class CardRepo {}\n'
        'abstract interface class NoteRepositoryInterface {}\n'
        'class Impl {}\n'
        'abstract class _Private {}\n'
        '@freezed\nabstract class Writes with _\$Writes {}\n',
      ),
      <int>[1, 2],
    );
  });

  test('applies under domain/repositories only', () {
    final RepositoryInterfaceSuffixRule r = RepositoryInterfaceSuffixRule();
    expect(r.appliesTo(path), isTrue);
    expect(
      r.appliesTo('packages/a/lib/src/data/repositories/deck.dart'),
      isFalse,
    );
  });
}
