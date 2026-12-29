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

  test('a concrete final, base or mixin class is not a contract', () {
    expect(
      run('final class DeckA {}\nbase class DeckB {}\nmixin class DeckC {}\n'),
      <int>[],
    );
  });

  test('a class annotated Freezed with a capital F is not a contract', () {
    expect(
      run(
        '@Freezed(unionKey: "t")\nabstract class Ev with _\$Ev {}\n'
        'abstract class Deck {}\n',
      ),
      <int>[3],
    );
  });

  test('a name that only contains the suffix is still flagged', () {
    expect(run('abstract class RepositoryInterfaceHelper {}\n'), <int>[1]);
  });

  test('reports the exact message naming the suffix', () {
    expect(
      violationMessages(
        RepositoryInterfaceSuffixRule(),
        'abstract class DeckRepository {}\n',
        path: path,
      ),
      <String>[
        '1 DeckRepository is a repository contract; name it `<Name>RepositoryInterface`',
      ],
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
