import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  group('parseUnifiedDiff', () {
    test('returns nothing for an empty diff', () {
      expect(parseUnifiedDiff(''), isEmpty);
    });

    test(
      'reads removed and added lines with their base and head line numbers',
      () {
        final List<FileChange> files = parseUnifiedDiff(
          'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
          'index 1111111..2222222 100644\n'
          '--- a/packages/a/lib/x.dart\n'
          '+++ b/packages/a/lib/x.dart\n'
          '@@ -3,2 +3 @@ void f() {\n'
          '-old one\n'
          '-old two\n'
          '+new one\n',
        );
        expect(files, hasLength(1));
        final FileChange f = files.single;
        expect(f.path, 'packages/a/lib/x.dart');
        expect(f.oldPath, isNull);
        expect(f.deleted, isFalse);
        expect(f.created, isFalse);
        expect(
          f.removed.map((ChangedLine l) => (l.line, l.text, l.hunk)),
          <(int, String, int)>[(3, 'old one', 0), (4, 'old two', 0)],
        );
        expect(
          f.added.map((ChangedLine l) => (l.line, l.text, l.hunk)),
          <(int, String, int)>[(3, 'new one', 0)],
        );
      },
    );

    test('numbers hunks from zero within each file', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
        '--- a/packages/a/lib/x.dart\n'
        '+++ b/packages/a/lib/x.dart\n'
        '@@ -2 +2 @@\n'
        '-a\n'
        '+b\n'
        '@@ -10 +10 @@\n'
        '-c\n'
        '+d\n'
        '@@ -20 +20 @@\n'
        '-e\n'
        '+f\n',
      ).single;
      expect(f.removed.map((ChangedLine l) => (l.line, l.hunk)), <(int, int)>[
        (2, 0),
        (10, 1),
        (20, 2),
      ]);
      expect(f.added.map((ChangedLine l) => (l.text, l.hunk)), <(String, int)>[
        ('b', 0),
        ('d', 1),
        ('f', 2),
      ]);
    });

    test('restarts the hunk index for the next file', () {
      final List<FileChange> files = parseUnifiedDiff(
        'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
        '--- a/packages/a/lib/x.dart\n'
        '+++ b/packages/a/lib/x.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '+b\n'
        '@@ -5 +5 @@\n'
        '-c\n'
        '+d\n'
        'diff --git a/packages/b/lib/y.dart b/packages/b/lib/y.dart\n'
        '--- a/packages/b/lib/y.dart\n'
        '+++ b/packages/b/lib/y.dart\n'
        '@@ -7 +7 @@\n'
        '-e\n'
        '+f\n',
      );
      expect(files.map((FileChange f) => f.path), <String>[
        'packages/a/lib/x.dart',
        'packages/b/lib/y.dart',
      ]);
      expect(files[1].removed.single.hunk, 0);
      expect(files[1].added.single.hunk, 0);
    });

    test('reads a hunk that only adds, whose old count is 0', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
        '--- a/packages/a/lib/x.dart\n'
        '+++ b/packages/a/lib/x.dart\n'
        '@@ -10,0 +11,2 @@\n'
        '+first\n'
        '+second\n',
      ).single;
      expect(f.removed, isEmpty);
      expect(
        f.added.map((ChangedLine l) => (l.line, l.text, l.hunk)),
        <(int, String, int)>[(11, 'first', 0), (12, 'second', 0)],
      );
    });

    test('reads a hunk that only removes, whose new count is 0', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
        '--- a/packages/a/lib/x.dart\n'
        '+++ b/packages/a/lib/x.dart\n'
        '@@ -5,2 +4,0 @@\n'
        '-gone one\n'
        '-gone two\n',
      ).single;
      expect(f.added, isEmpty);
      expect(
        f.removed.map((ChangedLine l) => (l.line, l.text, l.hunk)),
        <(int, String, int)>[(5, 'gone one', 0), (6, 'gone two', 0)],
      );
    });

    test('keeps leading whitespace and empty lines in the text', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
        '--- a/packages/a/lib/x.dart\n'
        '+++ b/packages/a/lib/x.dart\n'
        '@@ -1,2 +1,2 @@\n'
        '-  indented\n'
        '-\n'
        '+    deeper\n'
        '+\n',
      ).single;
      expect(f.removed.map((ChangedLine l) => l.text), <String>[
        '  indented',
        '',
      ]);
      expect(f.added.map((ChangedLine l) => l.text), <String>[
        '    deeper',
        '',
      ]);
    });

    test('ignores the no-newline-at-end-of-file marker', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
        '--- a/packages/a/lib/x.dart\n'
        '+++ b/packages/a/lib/x.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '\\ No newline at end of file\n'
        '+b\n',
      ).single;
      expect(f.removed.map((ChangedLine l) => l.text), <String>['a']);
      expect(f.added.map((ChangedLine l) => l.text), <String>['b']);
    });

    test('marks a deleted file, keeps its base path and removed lines', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/test/x_test.dart b/packages/a/test/x_test.dart\n'
        'deleted file mode 100644\n'
        'index 1111111..0000000\n'
        '--- a/packages/a/test/x_test.dart\n'
        '+++ /dev/null\n'
        '@@ -1,2 +0,0 @@\n'
        '-line one\n'
        '-line two\n',
      ).single;
      expect(f.path, 'packages/a/test/x_test.dart');
      expect(f.deleted, isTrue);
      expect(f.created, isFalse);
      expect(f.added, isEmpty);
      expect(
        f.removed.map((ChangedLine l) => (l.line, l.text)),
        <(int, String)>[(1, 'line one'), (2, 'line two')],
      );
    });

    test('marks a created file with every line added and no base source', () {
      final List<String> asked = <String>[];
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/lib/n.dart b/packages/a/lib/n.dart\n'
        'new file mode 100644\n'
        'index 0000000..2222222\n'
        '--- /dev/null\n'
        '+++ b/packages/a/lib/n.dart\n'
        '@@ -0,0 +1,2 @@\n'
        '+one\n'
        '+two\n',
        baseSource: (String path) {
          asked.add(path);
          return 'ignored';
        },
      ).single;
      expect(f.path, 'packages/a/lib/n.dart');
      expect(f.created, isTrue);
      expect(f.deleted, isFalse);
      expect(f.baseSource, isNull);
      expect(asked, isEmpty);
      expect(f.removed, isEmpty);
      expect(f.added.map((ChangedLine l) => (l.line, l.text)), <(int, String)>[
        (1, 'one'),
        (2, 'two'),
      ]);
    });

    test('records the old path of a rename with edits', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/lib/old.dart b/packages/a/lib/new.dart\n'
        'similarity index 80%\n'
        'rename from packages/a/lib/old.dart\n'
        'rename to packages/a/lib/new.dart\n'
        'index 1111111..2222222 100644\n'
        '--- a/packages/a/lib/old.dart\n'
        '+++ b/packages/a/lib/new.dart\n'
        '@@ -4 +4 @@\n'
        '-before\n'
        '+after\n',
      ).single;
      expect(f.path, 'packages/a/lib/new.dart');
      expect(f.oldPath, 'packages/a/lib/old.dart');
      expect(f.created, isFalse);
      expect(f.deleted, isFalse);
      expect(f.removed.single.line, 4);
      expect(f.added.single.text, 'after');
    });

    test('records a pure rename that has no hunks', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/test/old_test.dart b/packages/a/test/new_test.dart\n'
        'similarity index 100%\n'
        'rename from packages/a/test/old_test.dart\n'
        'rename to packages/a/test/new_test.dart\n',
      ).single;
      expect(f.path, 'packages/a/test/new_test.dart');
      expect(f.oldPath, 'packages/a/test/old_test.dart');
      expect(f.removed, isEmpty);
      expect(f.added, isEmpty);
    });

    test('has no old path on a plain modification', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/tool/x.dart b/tool/x.dart\n'
        '--- a/tool/x.dart\n'
        '+++ b/tool/x.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '+b\n',
      ).single;
      expect(f.oldPath, isNull);
    });

    test('fills baseSource from the callback, asked for the base path', () {
      final List<String> asked = <String>[];
      String? source(String path) {
        asked.add(path);
        return 'base of $path';
      }

      final List<FileChange> files = parseUnifiedDiff(
        'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
        '--- a/packages/a/lib/x.dart\n'
        '+++ b/packages/a/lib/x.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '+b\n'
        'diff --git a/packages/a/lib/old.dart b/packages/a/lib/new.dart\n'
        'similarity index 100%\n'
        'rename from packages/a/lib/old.dart\n'
        'rename to packages/a/lib/new.dart\n'
        'diff --git a/packages/a/lib/d.dart b/packages/a/lib/d.dart\n'
        'deleted file mode 100644\n'
        '--- a/packages/a/lib/d.dart\n'
        '+++ /dev/null\n'
        '@@ -1 +0,0 @@\n'
        '-z\n',
        baseSource: source,
      );
      expect(files[0].baseSource, 'base of packages/a/lib/x.dart');
      expect(files[1].baseSource, 'base of packages/a/lib/old.dart');
      expect(files[2].baseSource, 'base of packages/a/lib/d.dart');
      expect(asked, <String>[
        'packages/a/lib/x.dart',
        'packages/a/lib/old.dart',
        'packages/a/lib/d.dart',
      ]);
    });

    test('leaves baseSource null without a callback', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/tool/x.dart b/tool/x.dart\n'
        '--- a/tool/x.dart\n'
        '+++ b/tool/x.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '+b\n',
      ).single;
      expect(f.baseSource, isNull);
    });

    test('keeps files in diff order', () {
      final List<FileChange> files = parseUnifiedDiff(
        'diff --git a/tool/b.dart b/tool/b.dart\n'
        '--- a/tool/b.dart\n'
        '+++ b/tool/b.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '+b\n'
        'diff --git a/tool/a.dart b/tool/a.dart\n'
        '--- a/tool/a.dart\n'
        '+++ b/tool/a.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '+b\n',
      );
      expect(files.map((FileChange f) => f.path), <String>[
        'tool/b.dart',
        'tool/a.dart',
      ]);
    });

    test('marks a binary file, with no base source and no lines', () {
      final List<String> asked = <String>[];
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/img.png b/packages/a/img.png\n'
        'index 1111111..2222222 100644\n'
        'Binary files a/packages/a/img.png and b/packages/a/img.png differ\n',
        baseSource: (String path) {
          asked.add(path);
          return 'ignored';
        },
      ).single;
      expect(f.path, 'packages/a/img.png');
      expect(f.binary, isTrue);
      expect(f.created, isFalse);
      expect(f.deleted, isFalse);
      expect(f.baseSource, isNull);
      expect(asked, isEmpty);
      expect(f.removed, isEmpty);
      expect(f.added, isEmpty);
    });

    test('ignores hunks and metadata before the first file header', () {
      expect(
        parseUnifiedDiff('@@ -1 +1 @@\n-a\n+b\nnew file mode 100644\n'),
        isEmpty,
      );
    });

    test('keeps metadata before the first header out of the first file', () {
      final FileChange f = parseUnifiedDiff(
        'new file mode 100644\n'
        'diff --git a/tool/x.dart b/tool/x.dart\n'
        '--- a/tool/x.dart\n'
        '+++ b/tool/x.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '+b\n',
      ).single;
      expect(f.created, isFalse);
      expect(f.path, 'tool/x.dart');
      expect(f.added.map((ChangedLine l) => l.text), <String>['b']);
    });

    test('leaves baseSource null when the callback returns null', () {
      final List<String> asked = <String>[];
      final FileChange f = parseUnifiedDiff(
        'diff --git a/packages/a/lib/x.dart b/packages/a/lib/x.dart\n'
        '--- a/packages/a/lib/x.dart\n'
        '+++ b/packages/a/lib/x.dart\n'
        '@@ -1 +1 @@\n'
        '-a\n'
        '+b\n',
        baseSource: (String path) {
          asked.add(path);
          return null;
        },
      ).single;
      expect(asked, <String>['packages/a/lib/x.dart']);
      expect(f.baseSource, isNull);
    });

    test('keeps a file whose header has no metadata or hunks', () {
      final FileChange f = parseUnifiedDiff(
        'diff --git a/tool/x.dart b/tool/x.dart\n',
      ).single;
      expect(f.path, 'tool/x.dart');
      expect(f.oldPath, isNull);
      expect(f.created, isFalse);
      expect(f.deleted, isFalse);
      expect(f.binary, isFalse);
      expect(f.removed, isEmpty);
      expect(f.added, isEmpty);
    });
  });
}
