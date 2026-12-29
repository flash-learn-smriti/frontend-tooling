import 'package:test/test.dart';
import 'package:ws_runner/src/lint/word_scan.dart';

const String _greek =
    'alpha beta gamma delta epsilon zeta eta theta iota kappa '
    'lambda mu nu xi omicron rho sigma upsilon';

void main() {
  test('findWords returns only whole identifiers, case-sensitively', () {
    expect(
      findWords(
        <String>['final saved = save;', 'Save'],
        <String>{'save', 'sav', 'Save'},
      ),
      equals(<String>{'save', 'Save'}),
    );
  });

  test('findWords matches a token only when its length is the same', () {
    expect(findWords(<String>['saver savex sav'], <String>{'save'}), isEmpty);
  });

  test('findWords treats punctuation as a boundary and keeps underscores', () {
    expect(
      findWords(<String>['a.save(1)+save_x;'], <String>{'save', 'save_x'}),
      equals(<String>{'save', 'save_x'}),
    );
  });

  test('findWords keeps digits inside an identifier', () {
    expect(
      findWords(<String>['v2 x2y'], <String>{'v', 'v2', 'x2y'}),
      equals(<String>{'v2', 'x2y'}),
    );
  });

  test('findWords skips full-line comments of every leading whitespace', () {
    expect(
      findWords(
        <String>['\t// save\n\u00A0// load\n\u3000\r// tail\n'],
        <String>{'save', 'load', 'tail'},
      ),
      isEmpty,
    );
  });

  test('findWords skips a comment line that has no trailing newline', () {
    expect(findWords(<String>['x\n// save'], <String>{'save'}), isEmpty);
  });

  test('findWords reads the line after a comment', () {
    expect(
      findWords(<String>['// note\nsave'], <String>{'save', 'note'}),
      equals(<String>{'save'}),
    );
  });

  test('findWords does not treat a single slash as a comment', () {
    expect(
      findWords(<String>['/ save'], <String>{'save'}),
      equals(<String>{'save'}),
    );
  });

  test('findWords finds a token that ends the source', () {
    expect(
      findWords(<String>['x = save'], <String>{'save'}),
      equals(<String>{'save'}),
    );
  });

  test('findWords returns nothing for empty sources or empty words', () {
    expect(findWords(<String>[], <String>{'a'}), isEmpty);
    expect(findWords(<String>['save'], <String>{}), isEmpty);
    expect(findWords(<String>[], <String>{}), isEmpty);
  });

  test('findWords lists words in the order they first appear', () {
    expect(
      findWords(
        <String>['alpha', 'beta gamma', 'delta'],
        <String>{'delta', 'gamma', 'zeta', 'alpha'},
      ).toList(),
      equals(<String>['alpha', 'gamma', 'delta']),
    );
  });

  test('findWords finds every word of a table with many probes', () {
    expect(
      findWords(
        <String>[_greek],
        <String>{
          'alpha',
          'beta',
          'gamma',
          'delta',
          'epsilon',
          'zeta',
          'eta',
          'theta',
          'iota',
          'kappa',
          'lambda',
          'mu',
          'nu',
          'xi',
          'omicron',
          'pi',
          'rho',
          'sigma',
          'tau',
          'upsilon',
        },
      ),
      equals(<String>{
        'alpha',
        'beta',
        'gamma',
        'delta',
        'epsilon',
        'zeta',
        'eta',
        'theta',
        'iota',
        'kappa',
        'lambda',
        'mu',
        'nu',
        'xi',
        'omicron',
        'rho',
        'sigma',
        'upsilon',
      }),
    );
  });

  test('findMemberNames finds only names right after a dot', () {
    expect(
      findMemberNames(
        <String>['x.save(1); save; y. load; w.tail'],
        <String>{'save', 'load', 'tail'},
      ),
      equals(<String>{'save', 'tail'}),
    );
  });

  test('findMemberNames follows a dotted chain', () {
    expect(
      findMemberNames(<String>['a.b.c'], <String>{'a', 'b', 'c'}),
      equals(<String>{'b', 'c'}),
    );
  });

  test(
    'findMemberNames matches a whole member name with digits and underscores',
    () {
      expect(
        findMemberNames(<String>['x.v2_y.z'], <String>{'v2', 'v2_y'}),
        equals(<String>{'v2_y'}),
      );
    },
  );

  test('findMemberNames handles empty segments between dots', () {
    expect(
      findMemberNames(<String>['a..save'], <String>{'save'}),
      equals(<String>{'save'}),
    );
    expect(findMemberNames(<String>['x.'], <String>{'x'}), isEmpty);
  });

  test('findMemberNames rejects a prefix or a longer name', () {
    expect(
      findMemberNames(<String>['x.saved x.sav'], <String>{'save'}),
      isEmpty,
    );
  });

  test('findMemberNames returns nothing for empty sources or keys', () {
    expect(findMemberNames(<String>[], <String>{'a'}), isEmpty);
    expect(findMemberNames(<String>['x.a'], <String>{}), isEmpty);
  });

  test('findMemberNames lists names in source order', () {
    expect(
      findMemberNames(
        <String>['x.one', 'y.two', 'z.three'],
        <String>{'three', 'one'},
      ).toList(),
      equals(<String>['one', 'three']),
    );
  });
}
