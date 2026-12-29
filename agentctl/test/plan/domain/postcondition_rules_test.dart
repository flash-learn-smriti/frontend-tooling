import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/plan/domain/postcondition_rules.dart';
import 'package:agentctl/src/plan/domain/step_rules.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart' show HostLayout;

import '../../support/plan_builders.dart';
import '../../support/recording_shell.dart';

const String _kPath = 'docs/specs/topic/chains/01-a/01-01-a.md';
const List<String> _kDemo = <String>['packages/demo'];

Step _step(String extra) => Step.parse(
  _kPath,
  '---\nid: 01-01\npackages: [demo]\ntdd: none\n$extra---\n# 01-01\n',
);

List<String> _issues(String extra, {List<String> dirs = _kDemo}) =>
    postconditionIssues(_step(extra), dirs);

void main() {
  group('Step postcondition accessors', () {
    test('deletes, moves and exports are empty when absent', () {
      final Step step = _step('');
      expect(step.deletes, isEmpty);
      expect(step.moves, isEmpty);
      expect(step.exports, isEmpty);
    });

    test('deletes lists the entries in order', () {
      final Step step = _step('deletes:\n  - lib/src/shell.dart\n  - Foo\n');
      expect(step.deletes, <String>['lib/src/shell.dart', 'Foo']);
    });

    test('deletes accepts an Owner.name entry as written', () {
      final Step step = _step('deletes:\n  - Socket.close\n');
      expect(step.deletes, <String>['Socket.close']);
    });

    test('moves maps each from path to its to path', () {
      final Step step = _step('moves:\n  lib/src/a.dart: lib/src/b.dart\n');
      expect(step.moves, <String, String>{'lib/src/a.dart': 'lib/src/b.dart'});
    });

    test('exports maps each barrel to its symbols, keeping the - prefix', () {
      final Step step = _step(
        'exports:\n  lib/demo.dart:\n    - Foo\n    - "-Bar"\n',
      );
      expect(step.exports, <String, List<String>>{
        'lib/demo.dart': <String>['Foo', '-Bar'],
      });
    });
  });

  group('postconditionIssues', () {
    test('well-formed deletes, moves and exports give no issues', () {
      expect(
        _issues(
          'deletes:\n'
          '  - lib/src/shell.dart\n'
          '  - packages/demo/lib/a.dart\n'
          '  - Foo\n'
          'moves:\n'
          '  lib/src/old.dart: lib/src/new.dart\n'
          'exports:\n'
          '  lib/demo.dart:\n'
          '    - Foo\n'
          '    - "-Bar"\n',
        ),
        isEmpty,
      );
    });

    test('a delete path inside another package is reported', () {
      expect(
        _issues('deletes:\n  - packages/other/lib/a.dart\n'),
        equals(<String>[
          "deletes: packages/other/lib/a.dart is not a path inside the step's packages",
        ]),
      );
    });

    test('a delete path that escapes with .. is reported', () {
      expect(
        _issues('deletes:\n  - ../x/y\n'),
        equals(<String>[
          "deletes: ../x/y is not a path inside the step's packages",
        ]),
      );
    });

    test('a bare file name in deletes is neither a path nor a symbol', () {
      expect(
        _issues('deletes:\n  - shell.dart\n'),
        equals(<String>['deletes: shell.dart is neither a path nor a symbol']),
      );
    });

    test('deletes that is not a list is reported', () {
      expect(
        _issues('deletes: lib/src/shell.dart\n'),
        equals(<String>['deletes: must be a list of paths and symbols']),
      );
    });

    test('an empty deletes entry is reported as the wrong shape', () {
      expect(
        _issues('deletes:\n  - ""\n'),
        equals(<String>['deletes: must be a list of paths and symbols']),
      );
    });

    test('moves that is not a map is reported', () {
      expect(
        _issues('moves:\n  - lib/a.dart\n'),
        equals(<String>['moves: must map each from path to its to path']),
      );
    });

    test('a moves to path outside the packages is reported', () {
      expect(
        _issues('moves:\n  lib/a.dart: ../b.dart\n'),
        equals(<String>[
          "moves: ../b.dart is not a path inside the step's packages",
        ]),
      );
    });

    test('a moves from path outside the packages is reported', () {
      expect(
        _issues('moves:\n  ../a.dart: lib/b.dart\n'),
        equals(<String>[
          "moves: ../a.dart is not a path inside the step's packages",
        ]),
      );
    });

    test('a moves entry whose from equals to is reported', () {
      expect(
        _issues('moves:\n  lib/a.dart: lib/a.dart\n'),
        equals(<String>['moves: lib/a.dart moves onto itself']),
      );
    });

    test('a move onto itself through a . segment is reported', () {
      expect(
        _issues('moves:\n  lib/a.dart: lib/./a.dart\n'),
        equals(<String>['moves: lib/a.dart moves onto itself']),
      );
    });

    test('a move onto itself through an empty segment is reported', () {
      expect(
        _issues('moves:\n  lib/a.dart: lib//a.dart\n'),
        equals(<String>['moves: lib/a.dart moves onto itself']),
      );
    });

    test('a moves target that is also in deletes is reported', () {
      expect(
        _issues('deletes:\n  - lib/b.dart\nmoves:\n  lib/a.dart: lib/b.dart\n'),
        equals(<String>['moves: lib/b.dart is also in deletes:']),
      );
    });

    test('a symbol both required and forbidden in one barrel is reported', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - Foo\n    - "-Foo"\n'),
        equals(<String>[
          'exports: lib/demo.dart both requires and forbids Foo',
        ]),
      );
    });

    test('exports that is not a map is reported', () {
      expect(
        _issues('exports:\n  - Foo\n'),
        equals(<String>['exports: must map each barrel to a list of symbols']),
      );
    });

    test('exports whose value is not a list is reported', () {
      expect(
        _issues('exports:\n  lib/demo.dart: Foo\n'),
        equals(<String>['exports: must map each barrel to a list of symbols']),
      );
    });

    test('an exports barrel that is not a .dart file is reported', () {
      expect(
        _issues('exports:\n  lib/demo.txt:\n    - Foo\n'),
        equals(<String>[
          "exports: lib/demo.txt is not a barrel inside the step's packages",
        ]),
      );
    });

    test('an exports symbol that is not an identifier is reported', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - "Foo Bar"\n'),
        equals(<String>['exports: Foo Bar is not a symbol']),
      );
    });

    test(
      'a package-relative path is rejected when the step has two packages',
      () {
        expect(
          _issues(
            'deletes:\n  - lib/src/shell.dart\n',
            dirs: const <String>['packages/demo', 'packages/other'],
          ),
          equals(<String>[
            "deletes: lib/src/shell.dart is not a path inside the step's packages",
          ]),
        );
      },
    );

    test('a repo-relative path inside the step package is accepted when '
        'the step has two packages', () {
      expect(
        _issues(
          'deletes:\n  - packages/demo/lib/a.dart\n',
          dirs: const <String>['packages/demo', 'packages/other'],
        ),
        isEmpty,
      );
    });
  });

  group('resolveStepPath', () {
    test('a package-relative path is prefixed with the single package', () {
      expect(
        resolveStepPath('lib/src/shell.dart', _kDemo),
        'packages/demo/lib/src/shell.dart',
      );
    });

    test('a repo-relative packages/, apps/ or tool/ path is unchanged', () {
      HostLayout.apply(memberRoots: <String>['apps/', 'packages/', 'tool/']);
      addTearDown(HostLayout.reset);
      expect(
        resolveStepPath('packages/demo/lib/a.dart', _kDemo),
        'packages/demo/lib/a.dart',
      );
      expect(
        resolveStepPath('apps/smriti/lib/a.dart', _kDemo),
        'apps/smriti/lib/a.dart',
      );
      expect(
        resolveStepPath('tool/agentctl/x.dart', _kDemo),
        'tool/agentctl/x.dart',
      );
    });

    test('an absolute path or one with a .. segment resolves to null', () {
      expect(resolveStepPath('/etc/passwd', _kDemo), isNull);
      expect(resolveStepPath('lib/../../x.dart', _kDemo), isNull);
    });

    test('a package-relative path with two packages resolves to null', () {
      expect(
        resolveStepPath('lib/a.dart', const <String>[
          'packages/a',
          'packages/b',
        ]),
        isNull,
      );
    });
  });

  group('isSymbolEntry', () {
    test('identifiers and dollar-prefixed names are symbols', () {
      expect(isSymbolEntry('Foo'), isTrue);
      expect(isSymbolEntry('_private'), isTrue);
      expect(isSymbolEntry(r'$dollar'), isTrue);
    });

    test('file names and names with spaces are not symbols', () {
      expect(isSymbolEntry('shell.dart'), isFalse);
      expect(isSymbolEntry('Foo Bar'), isFalse);
      expect(isSymbolEntry('1Foo'), isFalse);
    });
  });

  group('stepIssues includes postconditions', () {
    Workspace newWs() =>
        Workspace('/w', RecordingShell(), files: MemoryFileStore())
          ..write('packages/demo/pubspec.yaml', 'name: demo\nversion: 0.1.0\n');

    List<String> issuesFor(String extra) {
      final Workspace ws = newWs();
      final String source =
          '---\nid: 01-01\ntitle: Demo\npackages: [demo]\ntdd: none\n'
          'commit: "feat(demo): add"\nverify:\n  - dart test\n'
          '$extra---\n## Goal\n\nDo a thing.\n\n## Do\n\n- Do it.\n';
      ws.write(_kPath, source);
      final Step step = Step.parse(_kPath, source);
      return stepIssues(
        ws,
        planOf(<List<Step>>[
          <Step>[step],
        ]),
        step,
        expectedId: '01-01',
      );
    }

    test('a bad deletes entry is reported with the step path prefix', () {
      expect(
        issuesFor('deletes:\n  - shell.dart\n'),
        contains('$_kPath: deletes: shell.dart is neither a path nor a symbol'),
      );
    });

    test('a well-formed deletes entry adds no deletes issue', () {
      final List<String> issues = issuesFor(
        'deletes:\n  - lib/src/shell.dart\n',
      );
      expect(issues.where((String i) => i.contains('frontmatter')), isEmpty);
      expect(issues.where((String i) => i.contains('deletes:')), isEmpty);
      expect(
        Step.parse(
          _kPath,
          '---\nid: 01-01\ntitle: Demo\npackages: [demo]\n'
          'tdd: none\ncommit: "feat(demo): add"\nverify:\n  - dart test\n'
          'deletes:\n  - lib/src/shell.dart\n---\n## Goal\n',
        ).deletes,
        <String>['lib/src/shell.dart'],
      );
    });
  });

  group('Owner.name symbol entries', () {
    test('Owner.name is a symbol entry', () {
      expect(isSymbolEntry('Socket.close'), isTrue);
      expect(isSymbolEntry('_Socket._close'), isTrue);
    });

    test(
      'an empty owner, an empty name or a third segment is not a symbol',
      () {
        expect(isSymbolEntry('.close'), isFalse);
        expect(isSymbolEntry('Socket.'), isFalse);
        expect(isSymbolEntry('Socket.close.now'), isFalse);
      },
    );

    test('a well-formed Owner.name in deletes: gives no issue', () {
      expect(_issues('deletes:\n  - Socket.close\n'), isEmpty);
    });

    test('a malformed Owner.name in deletes: is reported as neither', () {
      expect(
        _issues('deletes:\n  - Socket.close.now\n'),
        equals(<String>[
          'deletes: Socket.close.now is neither a path nor a symbol',
        ]),
      );
    });
  });

  group('moves and exports branches', () {
    test(
      'a moves target that is empty or null is reported as the wrong shape',
      () {
        expect(
          _issues('moves:\n  lib/a.dart: ""\n'),
          equals(<String>['moves: must map each from path to its to path']),
        );
        expect(
          _issues('moves:\n  lib/a.dart:\n'),
          equals(<String>['moves: must map each from path to its to path']),
        );
      },
    );

    test(
      'a moves target that is not a string is reported as the wrong shape',
      () {
        expect(
          _issues('moves:\n  lib/a.dart: 5\n'),
          equals(<String>['moves: must map each from path to its to path']),
        );
      },
    );

    test(
      'a moves target is not checked against a deletes that is not a list',
      () {
        expect(
          _issues('deletes: lib/b.dart\nmoves:\n  lib/a.dart: lib/b.dart\n'),
          equals(<String>['deletes: must be a list of paths and symbols']),
        );
      },
    );

    test('a symbol in deletes never collides with a moves target', () {
      expect(
        _issues('deletes:\n  - Foo\nmoves:\n  lib/a.dart: lib/b.dart\n'),
        isEmpty,
      );
    });

    test('an outside from and to that are equal report both paths and the '
        'move onto itself, in that order', () {
      expect(
        _issues('moves:\n  ../a.dart: ../a.dart\n'),
        equals(<String>[
          "moves: ../a.dart is not a path inside the step's packages",
          "moves: ../a.dart is not a path inside the step's packages",
          'moves: ../a.dart moves onto itself',
        ]),
      );
    });

    test('an exports barrel that is an empty list is reported as the wrong '
        'shape', () {
      expect(
        _issues('exports:\n  lib/demo.dart: []\n'),
        equals(<String>['exports: must map each barrel to a list of symbols']),
      );
    });

    test('an exports symbol that is not a string or is empty is reported as '
        'the wrong shape', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - 3\n'),
        equals(<String>['exports: must map each barrel to a list of symbols']),
      );
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - ""\n'),
        equals(<String>['exports: must map each barrel to a list of symbols']),
      );
    });

    test('a lone dash is reported as a symbol that is not a symbol', () {
      expect(
        _issues('exports:\n  lib/demo.dart:\n    - "-"\n'),
        equals(<String>['exports: - is not a symbol']),
      );
    });

    test('an exports barrel outside the packages is reported', () {
      expect(
        _issues('exports:\n  ../demo.dart:\n    - Foo\n'),
        equals(<String>[
          "exports: ../demo.dart is not a barrel inside the step's packages",
        ]),
      );
    });

    test('a forbidden symbol alone gives no issue', () {
      expect(_issues('exports:\n  lib/demo.dart:\n    - "-Foo"\n'), isEmpty);
    });

    test(
      'a forbidden symbol that is not an identifier is reported with its dash',
      () {
        expect(
          _issues('exports:\n  lib/demo.dart:\n    - "-Foo Bar"\n'),
          equals(<String>['exports: -Foo Bar is not a symbol']),
        );
      },
    );

    test('a bad barrel is reported before a barrel that both requires and '
        'forbids a symbol', () {
      expect(
        _issues(
          'exports:\n'
          '  lib/demo.txt:\n'
          '    - Foo\n'
          '  lib/demo.dart:\n'
          '    - Foo\n'
          '    - "-Foo"\n',
        ),
        equals(<String>[
          "exports: lib/demo.txt is not a barrel inside the step's packages",
          'exports: lib/demo.dart both requires and forbids Foo',
        ]),
      );
    });

    test('two bad symbols in one barrel are reported in list order', () {
      expect(
        _issues(
          'exports:\n  lib/demo.dart:\n    - "Foo Bar"\n    - "-Baz Q"\n',
        ),
        equals(<String>[
          'exports: Foo Bar is not a symbol',
          'exports: -Baz Q is not a symbol',
        ]),
      );
    });
  });
}
