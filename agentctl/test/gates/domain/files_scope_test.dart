import 'package:agentctl/src/gates/domain/files_scope.dart';
import 'package:test/test.dart';

const _bloc = 'packages/feature_deck/lib/src/presentation/bloc';
const _listed = '$_bloc/deck_form_bloc/deck_form_bloc.dart';

void main() {
  test('a listed file is covered (A21)', () {
    expect(coveredByFiles([_listed], _listed), isTrue);
  });

  test('a barrel.dart in the directory of a listed file is covered (A21)', () {
    expect(
      coveredByFiles([_listed], '$_bloc/deck_form_bloc/barrel.dart'),
      isTrue,
    );
  });

  test("a barrel.dart in another bloc's directory is not covered (A21)", () {
    expect(
      coveredByFiles([_listed], '$_bloc/deck_list_bloc/barrel.dart'),
      isFalse,
    );
  });

  test('a barrel.dart in a parent or a child directory of a listed file is '
      'not covered (A21)', () {
    expect(coveredByFiles([_listed], '$_bloc/barrel.dart'), isFalse);
    expect(
      coveredByFiles([_listed], '$_bloc/deck_form_bloc/src/barrel.dart'),
      isFalse,
    );
  });

  test('an unlisted file beside a listed one is not covered (A21)', () {
    expect(
      coveredByFiles([_listed], '$_bloc/deck_form_bloc/other.dart'),
      isFalse,
    );
  });

  test('partsOf reads either quote over two lines, and skips part of and '
      'package: parts (A22)', () {
    const lib = 'packages/demo/lib/src/user.dart';
    const source = '''
library;

part 'a.dart';
part "sub/b.dart";
part
    '../c.dart';
part 'package:demo/d.dart';
part of 'other.dart';
''';
    expect(partsOf(lib, source), [
      'packages/demo/lib/src/a.dart',
      'packages/demo/lib/src/sub/b.dart',
      'packages/demo/lib/c.dart',
    ]);
  });

  test('withoutListedParts drops only the listed part directives (A22)', () {
    const lib = 'packages/demo/lib/src/user.dart';
    const source = '''
part 'a.dart';
part 'b.dart';
part 'package:demo/a.dart';
''';
    expect(
      withoutListedParts(lib, source, ['packages/demo/lib/src/a.dart']),
      '''

part 'b.dart';
part 'package:demo/a.dart';
''',
    );
  });
}
