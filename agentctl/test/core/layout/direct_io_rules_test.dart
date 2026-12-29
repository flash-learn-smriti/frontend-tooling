import 'package:agentctl/src/core/layout/direct_io_rules.dart';
import 'package:test/test.dart';

void main() {
  test(
    'a legacy file calling File( is reported with its line and token (A7)',
    () {
      expect(
        directIoIssues(<String, String>{
          'lib/src/legacy/thing.dart': 'void f() {\n  final f = File(p);\n}\n',
        }),
        <String>['lib/src/legacy/thing.dart:2: direct io (File()'],
      );
    },
  );

  test('Directory.systemTemp, FileSystemEntity, RandomAccessFile, IOSink, FileMode, FileLock reported (A7)', () {
    expect(
      directIoIssues(<String, String>{
        'lib/src/legacy/a.dart':
            'final a = Directory.systemTemp;\n'
            'final b = FileSystemEntity.isFile(p);\n'
            'RandomAccessFile? c;\n'
            'IOSink? d;\n'
            'final e = FileMode.append;\n'
            'final f = FileLock.exclusive;\n',
      }),
      <String>[
        'lib/src/legacy/a.dart:1: direct io (Directory.)',
        'lib/src/legacy/a.dart:2: direct io (FileSystemEntity)',
        'lib/src/legacy/a.dart:3: direct io (RandomAccessFile)',
        'lib/src/legacy/a.dart:4: direct io (IOSink)',
        'lib/src/legacy/a.dart:5: direct io (FileMode)',
        'lib/src/legacy/a.dart:6: direct io (FileLock)',
      ],
    );
  });

  test('DateTime.now( is reported (A7)', () {
    expect(
      directIoIssues(<String, String>{
        'lib/src/legacy/b.dart': 'final t = DateTime.now();\n',
      }),
      <String>['lib/src/legacy/b.dart:1: direct io (DateTime.now()'],
    );
  });

  test('lib/src/workspace/data/ files, generated files and the rule file itself are exempt (A7)', () {
    const String generated = 'lib/src/model.${'g'}.dart';
    expect(
      directIoIssues(<String, String>{
        'lib/src/workspace/data/io.dart': 'final f = File(p);\n',
        generated: 'final f = File(p);\n',
        'lib/src/core/layout/direct_io_rules.dart': "final p = 'File(';\n",
      }),
      isEmpty,
    );
  });

  test('a comment is ignored and line numbers stay real after a block comment (A7)', () {
    expect(
      directIoIssues(<String, String>{
        'lib/src/legacy/c.dart':
            '// File(p)\nfinal s = 1; /* Directory.current */\n'
            '/* a\n b\n c */\nfinal t = DateTime.now();\n',
      }),
      <String>['lib/src/legacy/c.dart:6: direct io (DateTime.now()'],
    );
  });

  test('FileSystemFailure, files.read and a word that merely ends in File are not reported (A7)', () {
    expect(
      directIoIssues(<String, String>{
        'lib/src/legacy/d.dart':
            'final a = FileSystemFailure(x);\n'
            'final b = files.read(p);\n'
            'final c = MyFile(p);\n'
            'final d = readFile(p);\n',
      }),
      isEmpty,
    );
  });

  test('Platform.environment is reported as direct io (A5)', () {
    expect(
      directIoIssues(<String, String>{
        'lib/src/chain/domain/x.dart':
            "final h = Platform.environment['HOME'];\n",
      }),
      <String>[
        'lib/src/chain/domain/x.dart:1: direct io (Platform.environment)',
      ],
    );
  });

  test('Platform.environment in a workspace/data file or a comment is not reported (A5)', () {
    expect(
      directIoIssues(<String, String>{
        'lib/src/workspace/data/x.dart':
            "final h = Platform.environment['HOME'];\n",
        'lib/src/chain/domain/y.dart':
            "// final h = Platform.environment['HOME'];\n",
      }),
      isEmpty,
    );
  });

  test(
    'Link( and File.fromUri are reported; MyLink( and Linked( are not (A7)',
    () {
      expect(
        directIoIssues(<String, String>{
          'lib/src/legacy/e.dart':
              'final l = Link(p);\n'
              'final u = File.fromUri(x);\n'
              'final m = MyLink(p);\n'
              'final k = Linked(p);\n',
        }),
        <String>[
          'lib/src/legacy/e.dart:1: direct io (Link()',
          'lib/src/legacy/e.dart:2: direct io (File.)',
        ],
      );
    },
  );

  test('a line reports only its first matching pattern (A7)', () {
    expect(
      directIoIssues(<String, String>{
        'lib/src/legacy/f.dart': 'final a = [DateTime.now(), File(p)];\n',
      }),
      <String>['lib/src/legacy/f.dart:1: direct io (File()'],
    );
  });
}
