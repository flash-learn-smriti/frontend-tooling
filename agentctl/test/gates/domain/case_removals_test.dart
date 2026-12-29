import 'package:agentctl/src/gates/domain/case_removals.dart';
import 'package:test/test.dart';

String _cases(Iterable<String> names) =>
    <String>[for (final String n in names) "test('$n', () {});"].join('\n');

String _block(String name, String body) =>
    "  test('$name', () {\n    $body\n  });";

void main() {
  group('onlyRemovesCases', () {
    test('is true when the only change drops a listed case', () {
      expect(
        onlyRemovesCases(
          _cases(<String>['x', 'y']),
          _cases(<String>['y']),
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test('is false when a case is also added', () {
      expect(
        onlyRemovesCases(
          _cases(<String>['x']),
          _cases(<String>['y']),
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when the dropped case is not listed', () {
      expect(
        onlyRemovesCases(
          _cases(<String>['x']),
          _cases(const <String>[]),
          const <String>{},
        ),
        isFalse,
      );
    });

    test('is false when no case is lost', () {
      expect(
        onlyRemovesCases(
          _cases(<String>['x']),
          _cases(<String>['x']),
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a remaining case body is edited', () {
      expect(
        onlyRemovesCases(
          '${_block('x', 'expect(1, 1);')}\n${_block('y', 'expect(2, 2);')}\n',
          _block('y', 'expect(3, 3);'),
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is true when a removed multi-line case leaves the rest byte for byte', () {
      expect(
        onlyRemovesCases(
          '${_block('x', 'expect(1, 1);')}\n\n${_block('y', 'expect(2, 2);')}\n',
          '${_block('y', 'expect(2, 2);')}\n',
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    const String keep = "  test('y', () {\n    expect(2, 2);\n  });\n";

    test('is true for a dart-formatted case with its name on its own line', () {
      expect(
        onlyRemovesCases(
          "  test(\n    'x',\n    () {\n      expect(1, 1);\n    },\n  );\n$keep",
          keep,
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test('is true for a one-line case', () {
      expect(
        onlyRemovesCases(
          "  test('x', () { expect(1, 1); });\n$keep",
          keep,
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test('is true for a case closed by skip: or timeout:', () {
      expect(
        onlyRemovesCases(
          "  test('x', () {\n    expect(1, 1);\n  }, skip: true);\n$keep",
          keep,
          const <String>{'x'},
        ),
        isTrue,
      );
      expect(
        onlyRemovesCases(
          "  test('x', () {\n    expect(1, 1);\n  }, timeout: Timeout(Duration(seconds: 5)));\n$keep",
          keep,
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test('is true for a case whose name has an escaped quote', () {
      expect(
        onlyRemovesCases(
          "  test('it\\'s x', () {\n    expect(1, 1);\n  });\n$keep",
          keep,
          const <String>{"it's x"},
        ),
        isTrue,
      );
    });

    test('is true when a comment goes with its removed case', () {
      expect(
        onlyRemovesCases(
          "  // covers x\n  test('x', () {\n    expect(1, 1);\n  });\n$keep",
          keep,
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test('is true when an emptied group goes with its removed case', () {
      expect(
        onlyRemovesCases(
          "group('g', () {\n  test('x', () {\n    expect(1, 1);\n  });\n});\n$keep",
          keep,
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test(
      'is true when an import and a helper only the case used go with it',
      () {
        expect(
          onlyRemovesCases(
            "import 'dart:math';\n\nint _helper() => 1;\n\n"
            "  test('x', () {\n    expect(_helper(), 1);\n  });\n$keep",
            keep,
            const <String>{'x'},
          ),
          isTrue,
        );
      },
    );

    test('is false when a remaining case body is edited', () {
      expect(
        onlyRemovesCases(
          "${_block('x', 'expect(1, 1);')}\n${_block('y', 'expect(2, 2);')}\n",
          _block('y', 'expect(3, 3);'),
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when an expect is deleted from a remaining case', () {
      expect(
        onlyRemovesCases(
          "${_block('x', 'expect(1, 1);')}\n"
              "  test('y', () {\n    expect(2, 2);\n    expect(4, 4);\n  });\n",
          "  test('y', () {\n    expect(2, 2);\n  });\n",
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a case is added along with the removal', () {
      expect(
        onlyRemovesCases(
          "${_block('x', 'expect(1, 1);')}\n$keep",
          "$keep${_block('z', 'expect(5, 5);')}\n",
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a helper outside the cases is edited', () {
      expect(
        onlyRemovesCases(
          "int _f() => 1;\n${_block('x', 'expect(1, 1);')}\n$keep",
          'int _f() => 2;\n$keep',
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is true when a helper only the removed case used is dropped', () {
      expect(
        onlyRemovesCases(
          "int _helper() {\n  return 1;\n}\n\n${_block('x', 'expect(_helper(), 1);')}\n$keep",
          keep,
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test('is true when a group whose cases were all removed is gone', () {
      expect(
        onlyRemovesCases(
          "group('g', () {\n  setUp(() {});\n${_block('x', 'expect(1, 1);')}\n});\n$keep",
          keep,
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test('is true for two cases on one line when one is removed', () {
      expect(
        onlyRemovesCases(
          "  test('x', () {});  test('y', () {});\n",
          "  test('y', () {});\n",
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    test('is false when a line of a setUp in a remaining group is deleted', () {
      expect(
        onlyRemovesCases(
          "${_block('x', 'expect(1, 1);')}\ngroup('g', () {\n  setUp(() {\n    final int n = 1;\n    expect(n, 1);\n  });\n$keep});\n",
          "group('g', () {\n  setUp(() {\n    final int n = 1;\n  });\n$keep});\n",
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a whole setUp in a remaining group is deleted', () {
      expect(
        onlyRemovesCases(
          "${_block('x', 'expect(1, 1);')}\ngroup('g', () {\n  setUp(() {});\n$keep});\n",
          "group('g', () {\n$keep});\n",
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a late variable is deleted', () {
      expect(
        onlyRemovesCases(
          "void main() {\n  late final int n;\n${_block('x', 'expect(1, 1);')}\n$keep}\n",
          'void main() {\n$keep}\n',
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a line of a helper body is deleted', () {
      expect(
        onlyRemovesCases(
          "int _f(int a) {\n  final int b = a;\n  return b;\n}\n${_block('x', 'expect(1, 1);')}\n$keep",
          'int _f(int a) {\n  return a;\n}\n$keep',
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a const list element is deleted', () {
      expect(
        onlyRemovesCases(
          "const List<String> _kNames = <String>[\n  'a',\n  'b',\n];\n${_block('x', 'expect(1, 1);')}\n$keep",
          "const List<String> _kNames = <String>[\n  'a',\n];\n$keep",
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a line of a multi-line string is deleted', () {
      expect(
        onlyRemovesCases(
          "const String _s = '''\nline one\nline two\n''';\n${_block('x', 'expect(1, 1);')}\n$keep",
          "const String _s = '''\nline one\n''';\n$keep",
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    test('is false when a helper a remaining case uses is deleted', () {
      expect(
        onlyRemovesCases(
          "int _h() => 1;\n${_block('x', 'expect(1, 1);')}\n${_block('y', 'expect(_h(), 1);')}\n",
          "${_block('y', 'expect(_h(), 1);')}\n",
          const <String>{'x'},
        ),
        isFalse,
      );
    });

    for (final String call in <String>['runSuite();', "myTest('w', () {});"]) {
      test('is false when a dropped group still ran $call', () {
        expect(
          onlyRemovesCases(
            "void main() {\n${_block('x', 'expect(1, 1);')}\n  group('g', () {\n  setUp(() {});\n  $call\n});\n$keep}\n",
            'void main() {\n$keep}\n',
            const <String>{'x'},
          ),
          isFalse,
        );
      });
    }

    test('is true when a dropped group only had hooks left', () {
      expect(
        onlyRemovesCases(
          "void main() {\n  group('g', () {\n  late int n;\n  setUp(() {\n    reset(n);\n  });\n${_block('x', 'expect(1, 1);')}\n});\n$keep}\n",
          'void main() {\n$keep}\n',
          const <String>{'x'},
        ),
        isTrue,
      );
    });

    for (final String fixture in <String>[
      'class A {\n  int x;\n}',
      'name: demo\nversion: 1.0.0;',
    ]) {
      test('is true beside a string fixture that looks like code: '
          '${fixture.split('\n').first}', () {
        final String text = "const String _s = '''\n$fixture\n''';\n";
        final String kept = _block('y', 'expect(_s, isNotEmpty);');
        expect(
          onlyRemovesCases(
            "$text${_block('x', 'expect(1, 1);')}\n$kept\n",
            '$text$kept\n',
            const <String>{'x'},
          ),
          isTrue,
        );
      });
    }

    test('is false when either side is missing', () {
      expect(
        onlyRemovesCases(null, _cases(<String>['x']), const <String>{'x'}),
        isFalse,
      );
      expect(
        onlyRemovesCases(_cases(<String>['x']), null, const <String>{'x'}),
        isFalse,
      );
    });
  });
}
