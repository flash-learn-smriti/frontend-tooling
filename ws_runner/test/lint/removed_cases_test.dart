import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String _base =
    'void main() {\n'
    "  test('keep', () {\n"
    '    expect(1, 1);\n'
    '  });\n'
    '\n'
    "  test('gone', () {\n"
    '    expect(2, 2);\n'
    '  });\n'
    '}\n';

const String _groupBase =
    'void main() {\n'
    "  group('suite', () {\n"
    "    test('t', () {\n"
    '      expect(1, 1);\n'
    '    });\n'
    '  });\n'
    '}\n';

ChangedLine _line(int line, String text) =>
    ChangedLine(line: line, text: text, hunk: 0);

FileChange _file({
  List<ChangedLine> removed = const <ChangedLine>[],
  List<ChangedLine> added = const <ChangedLine>[],
  String? base = _base,
}) => FileChange(
  path: 'test/a_test.dart',
  removed: removed,
  added: added,
  baseSource: base,
);

final List<ChangedLine> _goneCase = <ChangedLine>[
  _line(6, "  test('gone', () {"),
  _line(7, '    expect(2, 2);'),
  _line(8, '  });'),
];

void main() {
  group('onlyRemovesListedTests allows', () {
    test('removing a listed case whole', () {
      expect(
        onlyRemovesListedTests(_file(removed: _goneCase), <String>['gone']),
        isTrue,
      );
    });

    test('removing only the declaration of a listed case', () {
      expect(
        onlyRemovesListedTests(
          _file(removed: <ChangedLine>[_line(6, "  test('gone', () {")]),
          <String>['gone'],
        ),
        isTrue,
      );
    });

    test('blank lines removed alongside a listed case', () {
      expect(
        onlyRemovesListedTests(
          _file(removed: <ChangedLine>[_line(5, ''), ..._goneCase]),
          <String>['gone'],
        ),
        isTrue,
      );
    });

    test('a listed group declaration removed alone', () {
      expect(
        onlyRemovesListedTests(
          _file(
            removed: <ChangedLine>[_line(2, "  group('suite', () {")],
            base: _groupBase,
          ),
          <String>['suite'],
        ),
        isTrue,
      );
    });

    test('added lines that are blank', () {
      expect(
        onlyRemovesListedTests(
          _file(removed: _goneCase, added: <ChangedLine>[_line(5, '  ')]),
          <String>['gone'],
        ),
        isTrue,
      );
    });
  });

  group('onlyRemovesListedTests rejects', () {
    test('removing only blank lines', () {
      expect(
        onlyRemovesListedTests(
          _file(removed: <ChangedLine>[_line(5, '')]),
          <String>['gone'],
        ),
        isFalse,
      );
    });

    test('a body line of a listed case without its declaration', () {
      expect(
        onlyRemovesListedTests(
          _file(removed: <ChangedLine>[_line(7, '    expect(2, 2);')]),
          <String>['gone'],
        ),
        isFalse,
      );
    });

    test('a line of a kept case', () {
      expect(
        onlyRemovesListedTests(
          _file(removed: <ChangedLine>[_line(3, '    expect(1, 1);')]),
          <String>['gone'],
        ),
        isFalse,
      );
    });

    test('a case that is removed but not listed', () {
      expect(
        onlyRemovesListedTests(_file(removed: _goneCase), <String>['keep']),
        isFalse,
      );
    });

    test('a non-blank added line', () {
      expect(
        onlyRemovesListedTests(
          _file(removed: _goneCase, added: <ChangedLine>[_line(1, '// x')]),
          <String>['gone'],
        ),
        isFalse,
      );
    });

    test('a group body line inside a removed test that is not listed', () {
      expect(
        onlyRemovesListedTests(
          _file(
            removed: <ChangedLine>[_line(4, '      expect(1, 1);')],
            base: _groupBase,
          ),
          <String>['suite'],
        ),
        isFalse,
      );
    });

    test('a case whose name is not a string literal', () {
      expect(
        onlyRemovesListedTests(
          _file(
            removed: <ChangedLine>[_line(2, '  test(label, () {')],
            base: 'void main() {\n  test(label, () {\n  });\n}\n',
          ),
          <String>['label'],
        ),
        isFalse,
      );
    });

    test('a call on a target that is not a case', () {
      expect(
        onlyRemovesListedTests(
          _file(
            removed: <ChangedLine>[_line(6, "  binding.test('gone', () {")],
            base: _base.replaceFirst(
              "  test('gone', () {",
              "  binding.test('gone', () {",
            ),
          ),
          <String>['gone'],
        ),
        isFalse,
      );
    });

    test('no removed lines', () {
      expect(onlyRemovesListedTests(_file(), <String>['gone']), isFalse);
    });

    test('an empty listed set', () {
      expect(
        onlyRemovesListedTests(_file(removed: _goneCase), <String>[]),
        isFalse,
      );
    });

    test('a missing base source', () {
      expect(
        onlyRemovesListedTests(_file(removed: _goneCase, base: null), <String>[
          'gone',
        ]),
        isFalse,
      );
    });
  });

  group('keepsNamedCases', () {
    test('a removal outside the named cases keeps them', () {
      expect(
        keepsNamedCases(
          _file(removed: <ChangedLine>[_line(7, '    expect(2, 2);')]),
          <String>['keep'],
        ),
        isTrue,
      );
    });

    test('a blank line between cases keeps both', () {
      expect(
        keepsNamedCases(_file(removed: <ChangedLine>[_line(5, '')]), <String>[
          'keep',
          'gone',
        ]),
        isTrue,
      );
    });

    test('a name not in the file protects nothing', () {
      expect(
        keepsNamedCases(
          _file(removed: <ChangedLine>[_line(3, '    expect(1, 1);')]),
          <String>['other'],
        ),
        isTrue,
      );
    });

    test('a removal inside a named case breaks it', () {
      expect(
        keepsNamedCases(
          _file(removed: <ChangedLine>[_line(3, '    expect(1, 1);')]),
          <String>['keep'],
        ),
        isFalse,
      );
    });

    test('the first and last lines of a named case count as inside', () {
      expect(
        keepsNamedCases(
          _file(removed: <ChangedLine>[_line(2, "  test('keep', () {")]),
          <String>['keep'],
        ),
        isFalse,
      );
      expect(
        keepsNamedCases(
          _file(removed: <ChangedLine>[_line(4, '  });')]),
          <String>['keep'],
        ),
        isFalse,
      );
    });

    test('an empty name list is rejected', () {
      expect(
        keepsNamedCases(
          _file(removed: <ChangedLine>[_line(7, '    expect(2, 2);')]),
          <String>[],
        ),
        isFalse,
      );
    });

    test('a missing base source is rejected', () {
      expect(
        keepsNamedCases(
          _file(
            removed: <ChangedLine>[_line(7, '    expect(2, 2);')],
            base: null,
          ),
          <String>['keep'],
        ),
        isFalse,
      );
    });
  });
}
