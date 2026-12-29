import 'package:agentctl/src/gates/domain/declarations.dart';
import 'package:agentctl/src/gates/domain/postcondition_checks.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:test/test.dart';

final class _Files implements SourceView {
  _Files(this.files);

  final Map<String, String> files;

  @override
  bool exists(String path) => files.containsKey(path);

  @override
  String read(String path) => files[path]!;

  @override
  List<String> dartFiles(String dir) => <String>[
    for (final String k in files.keys)
      if (k.startsWith('$dir/') && k.endsWith('.dart')) k,
  ]..sort();
}

const List<String> _kDirs = <String>['packages/demo'];

String _cases(Iterable<String> names) =>
    <String>[for (final String n in names) "test('$n', () {});"].join('\n');

Step _step(String extra) => Step.parse(
  'docs/specs/topic/chains/01-a/01-01-a.md',
  '---\nid: 01-01\npackages: [demo]\ntdd: none\n$extra---\n# 01-01\n',
);

List<String> _issues(String extra, Map<String, String> files) =>
    postconditionProblems(_step(extra), _kDirs, _Files(files));

void main() {
  group('deletes', () {
    test('a deleted path that still exists is reported', () {
      expect(
        _issues('deletes:\n  - lib/src/shell.dart\n', <String, String>{
          'packages/demo/lib/src/shell.dart': 'class Shell {}',
        }),
        equals(<String>['deletes: lib/src/shell.dart still exists']),
      );
    });

    test('a deleted path that is gone gives no issue', () {
      expect(
        _issues('deletes:\n  - lib/src/shell.dart\n', <String, String>{
          'packages/demo/lib/src/other.dart': 'class Other {}',
        }),
        isEmpty,
      );
    });

    test('a deleted symbol still declared in the step package is reported', () {
      expect(
        _issues('deletes:\n  - Shell\n', <String, String>{
          'packages/demo/lib/src/shell.dart': 'abstract class Shell {}',
        }),
        equals(<String>[
          'deletes: Shell still declared in packages/demo/lib/src/shell.dart',
        ]),
      );
    });

    test('a deleted symbol that is gone gives no issue', () {
      expect(
        _issues('deletes:\n  - Shell\n', <String, String>{
          'packages/demo/lib/src/shell.dart': 'class Other {}',
        }),
        isEmpty,
      );
    });

    test('a deleted const, method and return type with a space are still '
        'declared', () {
      expect(
        _issues(
          'deletes:\n  - kFoo\n  - Repo.loadAll\n  - mapped\n',
          <String, String>{
            'packages/demo/lib/src/a.dart':
                'const kFoo = 1;\n'
                'class Repo {\n  void loadAll() {}\n}\n'
                'Map<String, int> mapped() => <String, int>{};\n',
          },
        ),
        equals(<String>[
          'deletes: kFoo still declared in packages/demo/lib/src/a.dart',
          'deletes: Repo.loadAll still declared in packages/demo/lib/src/a.dart',
          'deletes: mapped still declared in packages/demo/lib/src/a.dart',
        ]),
      );
    });

    test('a local variable inside a function body is not a declaration', () {
      expect(
        _issues('deletes:\n  - kLocal\n', <String, String>{
          'packages/demo/lib/src/a.dart':
              'void f() {\n  final kLocal = 1;\n  print(kLocal);\n}\n',
        }),
        isEmpty,
      );
    });
  });

  group('moves', () {
    test('an import inside a comment is not a remaining importer', () {
      expect(
        _issues('moves:\n  lib/a.dart: lib/b.dart\n', <String, String>{
          'packages/demo/lib/b.dart': 'class A {}',
          'packages/other/lib/use.dart':
              "/*\nimport 'package:demo/a.dart';\n*/\nvoid f() {}\n",
        }),
        isEmpty,
      );
    });

    test('a moved file still at from, with no to, is reported', () {
      expect(
        _issues('moves:\n  lib/a.dart: lib/b.dart\n', <String, String>{
          'packages/demo/lib/a.dart': 'class A {}',
        }),
        equals(<String>[
          'moves: lib/a.dart still exists',
          'moves: lib/b.dart is missing',
        ]),
      );
    });

    test('an importer of the old package path is reported', () {
      expect(
        _issues('moves:\n  lib/a.dart: lib/b.dart\n', <String, String>{
          'packages/demo/lib/b.dart': 'class A {}',
          'packages/other/lib/use.dart':
              "import 'package:demo/a.dart';\nvoid f() {}\n",
        }),
        equals(<String>[
          'moves: packages/other/lib/use.dart still imports lib/a.dart',
        ]),
      );
    });

    test('a relative importer of the old path is reported', () {
      expect(
        _issues('moves:\n  lib/src/a.dart: lib/src/b.dart\n', <String, String>{
          'packages/demo/lib/src/b.dart': 'class A {}',
          'packages/demo/lib/src/use.dart': "import 'a.dart';\n",
        }),
        equals(<String>[
          'moves: packages/demo/lib/src/use.dart still imports lib/src/a.dart',
        ]),
      );
    });

    test('a clean move gives no issue', () {
      expect(
        _issues('moves:\n  lib/a.dart: lib/b.dart\n', <String, String>{
          'packages/demo/lib/b.dart': 'class A {}',
          'packages/other/lib/use.dart': "import 'package:demo/b.dart';\n",
        }),
        isEmpty,
      );
    });
  });

  group('exports', () {
    const Map<String, String> barrel = <String, String>{
      'packages/demo/lib/demo.dart':
          "export 'src/a.dart' show Foo;\n"
          "export 'src/b.dart';\n",
      'packages/demo/lib/src/a.dart': 'class Foo {}\nclass Hidden {}\n',
      'packages/demo/lib/src/b.dart': 'class Bar {}\n',
    };

    test('a symbol exported through show and through a whole file gives no issue', () {
      expect(
        _issues(
          'exports:\n  lib/demo.dart:\n    - Foo\n    - Bar\n    - "-Hidden"\n',
          barrel,
        ),
        isEmpty,
      );
    });

    test('a missing export is reported', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - Missing\n', barrel),
        equals(<String>['exports: lib/demo.dart does not export Missing']),
      );
    });

    test('a top-level const, getter and extension type are exported', () {
      expect(
        _issues(
          'exports:\n  lib/demo.dart:\n    - kFoo\n    - kBar\n    - Id\n',
          <String, String>{
            'packages/demo/lib/demo.dart': "export 'src/k.dart';\n",
            'packages/demo/lib/src/k.dart':
                'const kFoo = 1;\n'
                'int get kBar => 2;\n'
                'extension type Id(int v) {}\n',
          },
        ),
        isEmpty,
      );
    });

    test('a symbol declared in a part file of an exported library is '
        'exported', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - Part\n', <String, String>{
          'packages/demo/lib/demo.dart': "export 'src/a.dart';\n",
          'packages/demo/lib/src/a.dart': "part 'a_part.dart';\n",
          'packages/demo/lib/src/a_part.dart':
              "part of 'a.dart';\nclass Part {}\n",
        }),
        isEmpty,
      );
    });

    test('a symbol the barrel declares itself is exported, and a negated one '
        'is reported', () {
      const Map<String, String> own = <String, String>{
        'packages/demo/lib/demo.dart': 'class Own {}\n',
      };
      expect(_issues('exports:\n  lib/demo.dart:\n    - Own\n', own), isEmpty);
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - "-Own"\n', own),
        equals(<String>['exports: lib/demo.dart still exports Own']),
      );
    });

    test('a symbol that must stay hidden but is exported is reported', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - "-Bar"\n', barrel),
        equals(<String>['exports: lib/demo.dart still exports Bar']),
      );
    });
  });

  group('outsideTestFiles', () {
    final List<Change> changes = <Change>[
      const Change('M', 'packages/demo/test/a_test.dart'),
      const Change('M', 'packages/demo/test/b_test.dart'),
      const Change('M', 'packages/demo/test/support/s.dart'),
      const Change('M', 'packages/demo/lib/x.dart'),
    ];

    test('a test file outside tests: is reported', () {
      expect(
        outsideTestFiles(
          changes: changes,
          packageDirs: _kDirs,
          allowed: <String>{'packages/demo/test/a_test.dart'},
          moved: const <String>{},
        ),
        equals(<String>['packages/demo/test/b_test.dart']),
      );
    });

    test('a helper file that is not a *_test.dart case file is not a test '
        'case file', () {
      expect(
        outsideTestFiles(
          changes: const <Change>[
            Change('M', 'packages/demo/test/harness/fake.dart'),
          ],
          packageDirs: _kDirs,
          allowed: const <String>{},
          moved: const <String>{},
        ),
        isEmpty,
      );
    });

    test('a file listed in moves: as the origin of a case is allowed', () {
      expect(
        outsideTestFiles(
          changes: changes,
          packageDirs: _kDirs,
          allowed: <String>{'packages/demo/test/a_test.dart'},
          moved: <String>{'packages/demo/test/b_test.dart'},
        ),
        isEmpty,
      );
    });
  });

  group('movedCaseProblems', () {
    test('a case that leaves a file and appears in another without moves: '
        'is reported', () {
      expect(
        movedCaseProblems(
          before: <String, String>{
            'a_test.dart': _cases(<String>['x']),
          },
          after: <String, String>{
            'a_test.dart': _cases(const <String>[]),
            'b_test.dart': _cases(<String>['x']),
          },
          moves: const <String, String>{},
          removed: const <String>{},
        ),
        equals(<String>[
          'b_test.dart (case "x" moved from a_test.dart without moves:)',
        ]),
      );
    });

    test('a case moved along a listed moves: entry is not reported', () {
      expect(
        movedCaseProblems(
          before: <String, String>{
            'a_test.dart': _cases(<String>['x']),
          },
          after: <String, String>{
            'a_test.dart': _cases(const <String>[]),
            'b_test.dart': _cases(<String>['x']),
          },
          moves: const <String, String>{'a_test.dart': 'b_test.dart'},
          removed: const <String>{},
        ),
        isEmpty,
      );
    });

    test('a lost case that is listed as removed is not reported', () {
      expect(
        movedCaseProblems(
          before: <String, String>{
            'a_test.dart': _cases(<String>['x']),
          },
          after: <String, String>{
            'a_test.dart': _cases(const <String>[]),
            'b_test.dart': _cases(<String>['x']),
          },
          moves: const <String, String>{},
          removed: const <String>{'x'},
        ),
        isEmpty,
      );
    });

    test('a case that stays in a file and is also added to another is not '
        'reported', () {
      expect(
        movedCaseProblems(
          before: <String, String>{
            'a_test.dart': _cases(<String>['x']),
          },
          after: <String, String>{
            'a_test.dart': _cases(<String>['x']),
            'b_test.dart': _cases(<String>['x']),
          },
          moves: const <String, String>{},
          removed: const <String>{},
        ),
        isEmpty,
      );
    });
  });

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

  group('scope of the checks', () {
    test(
      'a deleted symbol declared outside the step packages is not reported',
      () {
        expect(
          _issues('deletes:\n  - Shell\n', <String, String>{
            'packages/other/lib/shell.dart': 'class Shell {}',
          }),
          isEmpty,
        );
      },
    );

    test('a test file outside the step packages is not reported', () {
      expect(
        outsideTestFiles(
          changes: const <Change>[
            Change('M', 'packages/other/test/x_test.dart'),
          ],
          packageDirs: _kDirs,
          allowed: const <String>{},
          moved: const <String>{},
        ),
        isEmpty,
      );
    });

    test('a stub missing at red is not drift', () {
      expect(
        stubDriftFindings(
          stubKeys('abstract interface class W {}'),
          headerIndex(const <String, String>{}),
          headerIndex(<String, String>{'lib/a.dart': 'mixin W {}'}),
        ),
        isEmpty,
      );
    });

    test('a case that is only removed from one file is not a move', () {
      expect(
        movedCaseProblems(
          before: <String, String>{
            'a_test.dart': _cases(<String>['x']),
          },
          after: <String, String>{'a_test.dart': _cases(const <String>[])},
          moves: const <String, String>{},
          removed: const <String>{'x'},
        ),
        isEmpty,
      );
    });
  });

  group('deletes: plain symbols and Owner.name', () {
    test('a plain symbol is not blocked by a member of another class', () {
      expect(
        _issues('deletes:\n  - close\n', <String, String>{
          'packages/demo/lib/src/socket.dart':
              'class Socket {\n  void close() {}\n}\n',
        }),
        isEmpty,
      );
    });

    test('a plain symbol still declared at top level is reported', () {
      expect(
        _issues('deletes:\n  - close\n', <String, String>{
          'packages/demo/lib/src/socket.dart': 'void close() {}\n',
        }),
        equals(<String>[
          'deletes: close still declared in packages/demo/lib/src/socket.dart',
        ]),
      );
    });

    test('an Owner.name still declared in that owner is reported', () {
      expect(
        _issues('deletes:\n  - Socket.close\n', <String, String>{
          'packages/demo/lib/src/socket.dart':
              'class Socket {\n  void close() {}\n}\n',
        }),
        equals(<String>[
          'deletes: Socket.close still declared in packages/demo/lib/src/socket.dart',
        ]),
      );
    });

    test('an Owner.name declared on a mixin owner is reported', () {
      expect(
        _issues('deletes:\n  - Socket.close\n', <String, String>{
          'packages/demo/lib/src/socket.dart':
              'mixin Socket {\n  void close() {}\n}\n',
        }),
        equals(<String>[
          'deletes: Socket.close still declared in packages/demo/lib/src/socket.dart',
        ]),
      );
    });

    test('an Owner.name is not blocked by a member of another owner', () {
      expect(
        _issues('deletes:\n  - Socket.close\n', <String, String>{
          'packages/demo/lib/src/pipe.dart':
              'class Pipe {\n  void close() {}\n}\n',
        }),
        isEmpty,
      );
    });

    test('an Owner.name is not blocked by a top-level declaration', () {
      expect(
        _issues('deletes:\n  - Socket.close\n', <String, String>{
          'packages/demo/lib/src/socket.dart': 'void close() {}\n',
        }),
        isEmpty,
      );
    });

    test('an Owner.name whose member is gone gives no issue', () {
      expect(
        _issues('deletes:\n  - Socket.close\n', <String, String>{
          'packages/demo/lib/src/socket.dart': 'class Socket {}\n',
        }),
        isEmpty,
      );
    });

    test('a plain symbol and an Owner.name both reported with their file', () {
      expect(
        _issues('deletes:\n  - close\n  - Socket.close\n', <String, String>{
          'packages/demo/lib/src/a.dart':
              'class Socket {\n  void close() {}\n}\n',
          'packages/demo/lib/src/b.dart': 'void close() {}\n',
        }),
        equals(<String>[
          'deletes: close still declared in packages/demo/lib/src/b.dart',
          'deletes: Socket.close still declared in packages/demo/lib/src/a.dart',
        ]),
      );
    });
  });

  group('exports: show and hide combinators', () {
    const Map<String, String> src = <String, String>{
      'packages/demo/lib/src/a.dart': 'class A {}\nclass B {}\n',
    };

    test('show and hide in one export: the shown name is exported', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - A\n', <String, String>{
          ...src,
          'packages/demo/lib/demo.dart': "export 'src/a.dart' show A hide B;\n",
        }),
        isEmpty,
      );
    });

    test('show and hide in one export: the hidden name is not exported', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - "-B"\n', <String, String>{
          ...src,
          'packages/demo/lib/demo.dart': "export 'src/a.dart' show A hide B;\n",
        }),
        isEmpty,
      );
    });

    test(
      'show and hide in one export: a hidden name is reported as missing',
      () {
        expect(
          _issues('exports:\n  lib/demo.dart:\n    - B\n', <String, String>{
            ...src,
            'packages/demo/lib/demo.dart':
                "export 'src/a.dart' show A hide B;\n",
          }),
          equals(<String>['exports: lib/demo.dart does not export B']),
        );
      },
    );

    test(
      'show and hide in one export: a name outside show is not exported',
      () {
        expect(
          _issues('exports:\n  lib/demo.dart:\n    - C\n', <String, String>{
            'packages/demo/lib/src/a.dart':
                'class A {}\nclass B {}\nclass C {}\n',
            'packages/demo/lib/demo.dart':
                "export 'src/a.dart' show A hide B;\n",
          }),
          equals(<String>['exports: lib/demo.dart does not export C']),
        );
      },
    );

    test('hide alone: the hidden name is reported as still exported when '
        'negated, and as missing when required', () {
      const Map<String, String> barrel = <String, String>{
        'packages/demo/lib/src/a.dart': 'class A {}\nclass B {}\n',
        'packages/demo/lib/demo.dart': "export 'src/a.dart' hide B;\n",
      };
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - A\n    - "-B"\n', barrel),
        isEmpty,
      );
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - B\n', barrel),
        equals(<String>['exports: lib/demo.dart does not export B']),
      );
    });

    test('a name hidden by one export and shown by another is exported', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - B\n', <String, String>{
          ...src,
          'packages/demo/lib/demo.dart':
              "export 'src/a.dart' hide B;\n"
              "export 'src/a.dart' show B;\n",
        }),
        isEmpty,
      );
    });
  });

  group('exports: conditional exports', () {
    const Map<String, String> files = <String, String>{
      'packages/demo/lib/src/io.dart': 'class IoThing {}\nclass Shared {}\n',
      'packages/demo/lib/src/web.dart': 'class WebThing {}\n',
    };

    test('the first URI of a conditional export is followed', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - IoThing\n', <String, String>{
          ...files,
          'packages/demo/lib/demo.dart':
              "export 'src/io.dart' if (dart.library.html) 'src/web.dart';\n",
        }),
        isEmpty,
      );
    });

    test('the URI of a conditional clause is not followed', () {
      expect(
        _issues(
          'exports:\n  lib/demo.dart:\n    - WebThing\n',
          <String, String>{
            ...files,
            'packages/demo/lib/demo.dart':
                "export 'src/io.dart' if (dart.library.html) 'src/web.dart';\n",
          },
        ),
        equals(<String>['exports: lib/demo.dart does not export WebThing']),
      );
    });

    test(
      'a conditional export followed by show exports only the shown name',
      () {
        const Map<String, String> barrel = <String, String>{
          'packages/demo/lib/src/io.dart':
              'class IoThing {}\nclass Shared {}\n',
          'packages/demo/lib/src/web.dart': 'class WebThing {}\n',
          'packages/demo/lib/demo.dart':
              "export 'src/io.dart' if (dart.library.html) 'src/web.dart' "
              'show IoThing;\n',
        };
        expect(
          _issues(
            'exports:\n  lib/demo.dart:\n    - IoThing\n    - "-Shared"\n',
            barrel,
          ),
          isEmpty,
        );
        expect(
          _issues('exports:\n  lib/demo.dart:\n    - Shared\n', barrel),
          equals(<String>['exports: lib/demo.dart does not export Shared']),
        );
      },
    );

    test('a conditional export followed by hide exports the rest of the first '
        'URI', () {
      const Map<String, String> barrel = <String, String>{
        'packages/demo/lib/src/io.dart': 'class IoThing {}\nclass Shared {}\n',
        'packages/demo/lib/src/web.dart': 'class WebThing {}\n',
        'packages/demo/lib/demo.dart':
            "export 'src/io.dart' if (dart.library.html) 'src/web.dart' "
            'hide Shared;\n',
      };
      expect(
        _issues(
          'exports:\n  lib/demo.dart:\n    - IoThing\n    - "-Shared"\n',
          barrel,
        ),
        isEmpty,
      );
    });

    test('a conditional export with several conditional clauses follows the '
        'first URI only', () {
      expect(
        _issues(
          'exports:\n  lib/demo.dart:\n    - IoThing\n    - "-WebThing"\n',
          <String, String>{
            ...files,
            'packages/demo/lib/src/native.dart': 'class NativeThing {}\n',
            'packages/demo/lib/demo.dart':
                "export 'src/io.dart'\n"
                "    if (dart.library.html) 'src/web.dart'\n"
                "    if (dart.library.ffi) 'src/native.dart';\n",
          },
        ),
        isEmpty,
      );
    });
  });

  group('exports: combinator order and conditional clause text', () {
    const Map<String, String> src = <String, String>{
      'packages/demo/lib/src/a.dart': 'class A {}\nclass B {}\n',
    };

    test('hide before show in one export: the shown name is exported and the '
        'hidden name is not', () {
      const Map<String, String> barrel = <String, String>{
        'packages/demo/lib/src/a.dart': 'class A {}\nclass B {}\n',
        'packages/demo/lib/demo.dart': "export 'src/a.dart' hide B show A;\n",
      };
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - A\n    - "-B"\n', barrel),
        isEmpty,
      );
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - B\n', barrel),
        equals(<String>['exports: lib/demo.dart does not export B']),
      );
    });

    test('a show word inside a conditional clause URI is not read as a '
        'combinator', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - A\n', <String, String>{
          ...src,
          'packages/demo/lib/demo.dart':
              "export 'src/a.dart' if (dart.library.io) 'src/show all.dart' "
              'show A;\n',
        }),
        isEmpty,
      );
    });

    test('a hide word inside a conditional clause URI does not hide names of '
        'the first URI', () {
      const Map<String, String> barrel = <String, String>{
        'packages/demo/lib/src/a.dart': 'class A {}\nclass B {}\n',
        'packages/demo/lib/demo.dart':
            "export 'src/a.dart' if (dart.library.io) 'src/hide me.dart' "
            'hide B;\n',
      };
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - A\n    - "-B"\n', barrel),
        isEmpty,
      );
    });
  });

  group('paths that do not resolve or resolve to nothing', () {
    test('a deleted path outside the step package is not checked', () {
      expect(
        _issues('deletes:\n  - "../lib/src/shell.dart"\n', <String, String>{
          'packages/demo/lib/src/shell.dart': 'class Shell {}',
        }),
        isEmpty,
      );
    });

    test('a move whose target does not resolve is not checked, even though '
        'its origin still exists', () {
      expect(
        _issues('moves:\n  lib/a.dart: "../b.dart"\n', <String, String>{
          'packages/demo/lib/a.dart': 'class A {}',
        }),
        isEmpty,
      );
    });

    test('an export from a barrel outside the step package is not checked', () {
      expect(
        _issues('exports:\n  "../demo.dart":\n    - Foo\n', <String, String>{
          'packages/demo/lib/demo.dart': 'class Foo {}',
        }),
        isEmpty,
      );
    });

    test('a negated symbol that is not exported gives no issue', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - "-Gone"\n', <String, String>{
          'packages/demo/lib/demo.dart': 'class Other {}',
        }),
        isEmpty,
      );
    });
  });

  group('deletes across several packages', () {
    test('a symbol declared only in a second package is reported with its '
        'file', () {
      expect(
        postconditionProblems(
          _step('deletes:\n  - Shell\n'),
          const <String>['packages/demo', 'packages/two'],
          _Files(<String, String>{
            'packages/demo/lib/a.dart': 'class Other {}',
            'packages/two/lib/s.dart': 'class Shell {}',
          }),
        ),
        equals(<String>[
          'deletes: Shell still declared in packages/two/lib/s.dart',
        ]),
      );
    });

    test(
      'a symbol declared in two packages is reported once, from the first',
      () {
        expect(
          postconditionProblems(
            _step('deletes:\n  - Shell\n'),
            const <String>['packages/demo', 'packages/two'],
            _Files(<String, String>{
              'packages/demo/lib/a.dart': 'class Shell {}',
              'packages/two/lib/b.dart': 'class Shell {}',
            }),
          ),
          equals(<String>[
            'deletes: Shell still declared in packages/demo/lib/a.dart',
          ]),
        );
      },
    );
  });

  group('export chains that loop or point at missing files', () {
    test('a cycle of exports ends without exporting the missing symbol', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - Missing\n', <String, String>{
          'packages/demo/lib/demo.dart': "export 'src/a.dart';\n",
          'packages/demo/lib/src/a.dart': "export '../demo.dart';\n",
        }),
        equals(<String>['exports: lib/demo.dart does not export Missing']),
      );
    });

    test('an export of a file that is not there does not export its names', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - Foo\n', <String, String>{
          'packages/demo/lib/demo.dart': "export 'src/gone.dart';\n",
        }),
        equals(<String>['exports: lib/demo.dart does not export Foo']),
      );
    });
  });

  group('deletes, moves and exports together', () {
    test(
      'the issues of all three come in the order deletes, moves, exports',
      () {
        expect(
          _issues(
            'exports:\n  lib/demo.dart:\n    - Missing\n'
            'moves:\n  lib/a.dart: lib/b.dart\n'
            'deletes:\n  - lib/gone.dart\n',
            <String, String>{
              'packages/demo/lib/demo.dart': 'class Foo {}\n',
              'packages/demo/lib/a.dart': 'class A {}\n',
              'packages/demo/lib/gone.dart': 'class Gone {}\n',
            },
          ),
          equals(<String>[
            'deletes: lib/gone.dart still exists',
            'moves: lib/a.dart still exists',
            'moves: lib/b.dart is missing',
            'exports: lib/demo.dart does not export Missing',
          ]),
        );
      },
    );
  });

  group('outsideTestFiles filters', () {
    test('generated, support, non-dart, non-suffixed and out-of-package '
        'changes are never reported', () {
      expect(
        outsideTestFiles(
          changes: const <Change>[
            Change('M', 'packages/demo/test/a_test.g.dart'),
            Change('M', 'packages/demo/test/support/s_test.dart'),
            Change('M', 'packages/demo/test/data.json'),
            Change('M', 'packages/demo/test/helper.dart'),
            Change('M', 'apps/other/test/c_test.dart'),
          ],
          packageDirs: _kDirs,
          allowed: const <String>{},
          moved: const <String>{},
        ),
        isEmpty,
      );
    });
  });
}
