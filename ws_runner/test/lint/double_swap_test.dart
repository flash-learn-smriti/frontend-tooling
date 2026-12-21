import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

const String kPath = 'packages/foo/test/a_test.dart';

const String kBase = '''
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart'
    show expect, test;

class MockFooBloc extends MockBloc<FooEvent, FooState>
    implements FooBloc {}

class FakeBar extends Fake implements Bar {
  @override
  int get id => 1;
}

void main() {
  test('x', () => expect(1, 1));
}
''';

ChangedLine _line(int line, String text) =>
    ChangedLine(line: line, text: text, hunk: 0);

final List<ChangedLine> kSwapRemoved = <ChangedLine>[
  _line(1, "import 'package:bloc_test/bloc_test.dart';"),
  _line(5, 'class MockFooBloc extends MockBloc<FooEvent, FooState>'),
  _line(6, '    implements FooBloc {}'),
  _line(7, ''),
];

final List<ChangedLine> kImportAdded = <ChangedLine>[
  _line(4, ''),
  _line(5, "import '../support/mock_foo_bloc.dart';"),
];

FileChange _change({
  List<ChangedLine>? removed,
  List<ChangedLine>? added,
  String? base = kBase,
}) => FileChange(
  path: kPath,
  removed: removed ?? kSwapRemoved,
  added: added ?? kImportAdded,
  baseSource: base,
);

void main() {
  group('isDoubleSwap accepts', () {
    test('a member-less double and its import swapped for a shared import', () {
      expect(isDoubleSwap(_change()), isTrue);
    });

    test('the swap with no import added', () {
      expect(isDoubleSwap(_change(added: const <ChangedLine>[])), isTrue);
    });

    test('a multi-line import removed with the double', () {
      expect(
        isDoubleSwap(
          _change(
            removed: <ChangedLine>[
              ...kSwapRemoved,
              _line(2, "import 'package:flutter_test/flutter_test.dart'"),
              _line(3, '    show expect, test;'),
            ],
            added: <ChangedLine>[
              _line(1, "import 'package:flutter_test/flutter_test.dart'"),
              _line(2, '    show expect, test, group;'),
            ],
          ),
        ),
        isTrue,
      );
    });
  });

  group('isDoubleSwap rejects', () {
    test('a created file, which has no base', () {
      expect(isDoubleSwap(_change(base: null)), isFalse);
    });

    test('an edit that removes only imports', () {
      expect(
        isDoubleSwap(_change(removed: <ChangedLine>[kSwapRemoved.first])),
        isFalse,
      );
    });

    test('a removed double that has members of its own', () {
      expect(
        isDoubleSwap(
          _change(
            removed: <ChangedLine>[
              _line(8, 'class FakeBar extends Fake implements Bar {'),
              _line(9, '  @override'),
              _line(10, '  int get id => 1;'),
              _line(11, '}'),
            ],
          ),
        ),
        isFalse,
      );
    });

    test('a removed line inside a test body', () {
      expect(
        isDoubleSwap(
          _change(
            removed: <ChangedLine>[
              ...kSwapRemoved,
              _line(14, "  test('x', () => expect(1, 1));"),
            ],
          ),
        ),
        isFalse,
      );
    });

    test('an added line that is not an import', () {
      expect(
        isDoubleSwap(
          _change(
            added: <ChangedLine>[
              ...kImportAdded,
              _line(9, 'const int kAnswer = 42;'),
            ],
          ),
        ),
        isFalse,
      );
    });

    test('an added export', () {
      expect(
        isDoubleSwap(
          _change(
            added: <ChangedLine>[
              _line(5, "export '../support/mock_foo_bloc.dart';"),
            ],
          ),
        ),
        isFalse,
      );
    });

    test('an added fragment of an import', () {
      expect(
        isDoubleSwap(
          _change(added: <ChangedLine>[_line(3, '    show expect, group;')]),
        ),
        isFalse,
      );
    });
  });
}
