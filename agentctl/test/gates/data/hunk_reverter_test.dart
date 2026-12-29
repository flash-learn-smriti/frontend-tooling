import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/data/hunk_reverter.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:agentctl/src/workspace/data/cp_tree_copier.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/tree_copier.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const String _kPackage = 'packages/demo';
const String _kLibRel = 'lib/stamp.dart';
const String _kTestRel = 'test/stamp_test.dart';

const String _kLib = '''
class Stamp {
  final DateTime at = clock.now();
  int total(int a, int b) {
    final int x = a + 1;
    final int y = b + 2;
    return x + y;
  }
}
''';

const MutationHunk _kClockHunk = MutationHunk(
  file: '$_kPackage/$_kLibRel',
  header: '@@ -2,1 +2,1 @@',
  removed: <String>['  final DateTime at = DateTime.now();'],
  added: <String>['  final DateTime at = clock.now();'],
);

const MutationHunk _kBlockHunk = MutationHunk(
  file: '$_kPackage/$_kLibRel',
  header: '@@ -3,3 +3,4 @@',
  removed: <String>['    return a + b + 3;'],
  added: <String>[
    '    final int x = a + 1;',
    '    final int y = b + 2;',
    '    return x + y;',
  ],
);

const MutationHunk _kAbsentHunk = MutationHunk(
  file: '$_kPackage/$_kLibRel',
  header: '@@ -9,1 +9,1 @@',
  removed: <String>['  old line'],
  added: <String>['  this line is nowhere in the file'],
);

class _NoGnuCopier implements TreeCopier {
  @override
  Future<bool> available() async => false;

  @override
  Future<Either<Failure, Unit>> copy(
    String root,
    List<String> relPaths,
    String to,
  ) => throw StateError('cp is unavailable');
}

class _FaultStore extends IoFileStore {
  _FaultStore({this.listAt, this.linkNamed, this.dirNamed});

  final String? listAt;
  final String? linkNamed;
  final String? dirNamed;
  final List<String> temps = <String>[];

  @override
  Either<Failure, String> createTemp(String prefix) {
    final Either<Failure, String> made = super.createTemp(prefix);
    return made.map((String path) {
      temps.add(path);
      return path;
    });
  }

  @override
  Either<Failure, List<FileEntry>> list(
    String dir, {
    bool recursive = false,
    bool followLinks = true,
  }) {
    if (dir == listAt) {
      return left(const Failure.fileSystem('LIST', 'no list'));
    }
    return super.list(dir, recursive: recursive, followLinks: followLinks);
  }

  @override
  Either<Failure, Unit> link(String target, String path) {
    if (p.basename(path) == linkNamed) {
      return left(const Failure.fileSystem('LINK', 'no link'));
    }
    return super.link(target, path);
  }

  @override
  Either<Failure, Unit> createDir(String path) {
    if (p.basename(path) == dirNamed) {
      return left(const Failure.fileSystem('DIR', 'no dir'));
    }
    return super.createDir(path);
  }
}

class _TrackingStore extends IoFileStore {
  final List<String> temps = <String>[];

  @override
  Either<Failure, String> createTemp(String prefix) {
    return super.createTemp(prefix)..map(temps.add);
  }
}

void main() {
  late Directory root;
  late ScratchHunkReverter reverter;
  final List<ScratchTree> made = <ScratchTree>[];

  String read(String base, String rel) =>
      File(p.join(base, rel)).readAsStringSync();

  setUp(() {
    root = Directory.systemTemp.createTempSync('hunk_reverter_');
    File(p.join(root.path, _kPackage, _kLibRel))
      ..createSync(recursive: true)
      ..writeAsStringSync(_kLib);
    File(p.join(root.path, _kPackage, _kTestRel))
      ..createSync(recursive: true)
      ..writeAsStringSync('void main() {}\n');
    const IoFileStore files = IoFileStore();
    reverter = ScratchHunkReverter(
      root: root.path,
      package: _kPackage,
      copier: CpTreeCopier(const IoShell(), files),
      files: files,
    );
  });

  tearDown(() async {
    for (final ScratchTree t in made) {
      if (Directory(t.path).existsSync()) {
        await t.dispose();
      }
    }
    made.clear();
    root.deleteSync(recursive: true);
  });

  Future<ScratchTree> revert(MutationHunk h) async {
    final Either<Failure, ScratchTree> r = await reverter.tryRevert(h);
    final ScratchTree t = r.getOrElse((Failure f) => fail(f.message));
    made.add(t);
    return t;
  }

  test(
    'reverting the clock hunk writes DateTime.now and spares the source',
    () async {
      final ScratchTree t = await revert(_kClockHunk);

      final String copy = read(t.path, _kLibRel);
      expect(copy, contains('final DateTime at = DateTime.now();'));
      expect(copy, isNot(contains('clock.now()')));
      expect(read(root.path, '$_kPackage/$_kLibRel'), _kLib);
      expect(p.isWithin(root.path, t.path), isFalse);
    },
  );

  test(
    'a multi-line added block is fully replaced by the removed lines',
    () async {
      final ScratchTree t = await revert(_kBlockHunk);

      final String copy = read(t.path, _kLibRel);
      expect(copy, contains('    return a + b + 3;'));
      expect(copy, isNot(contains('final int x = a + 1;')));
      expect(copy, isNot(contains('final int y = b + 2;')));
      expect(copy, isNot(contains('return x + y;')));
      expect(copy, contains('final DateTime at = clock.now();'));
      expect(
        copy,
        contains('  int total(int a, int b) {\n    return a + b + 3;\n  }'),
      );
    },
  );

  test('the copy carries the package test files', () async {
    final ScratchTree t = await revert(_kClockHunk);

    expect(read(t.path, _kTestRel), 'void main() {}\n');
  });

  test('identical reverts hash equal and differ from another hunk', () async {
    final ScratchTree a = await revert(_kClockHunk);
    final ScratchTree b = await revert(_kClockHunk);
    final ScratchTree c = await revert(_kBlockHunk);

    expect(a.path, isNot(b.path));
    expect(a.hash, isNotEmpty);
    expect(a.hash, b.hash);
    expect(a.hash, isNot(c.hash));
  });

  test('a changed test file changes the hash', () async {
    final ScratchTree before = await revert(_kClockHunk);
    File(p.join(root.path, _kPackage, _kTestRel)).writeAsStringSync('// x\n');
    final ScratchTree after = await revert(_kClockHunk);

    expect(after.hash, isNot(before.hash));
  });

  test('a one-byte change in an untouched lib file changes the hash', () async {
    File(p.join(root.path, _kPackage, 'lib/other.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('a');
    final ScratchTree before = await revert(_kClockHunk);
    File(p.join(root.path, _kPackage, 'lib/other.dart')).writeAsStringSync('b');
    final ScratchTree after = await revert(_kClockHunk);

    expect(after.hash, isNot(before.hash));
  });

  test('the scratch tree links the workspace and sibling packages, copying '
      'only the reverted one', () async {
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync('name: root\n');
    File(p.join(root.path, 'packages/other/lib/o.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('x');
    File(p.join(root.path, _kPackage, '.dart_tool/pub/workspace_ref.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');
    final ScratchTree t = await revert(_kClockHunk);
    final String container = p.dirname(p.dirname(t.path));

    expect(
      FileSystemEntity.isLinkSync(p.join(container, 'pubspec.yaml')),
      isTrue,
    );
    expect(
      FileSystemEntity.isLinkSync(p.join(container, 'packages/other')),
      isTrue,
    );
    expect(FileSystemEntity.isLinkSync(t.path), isFalse);
    expect(read(t.path, '.dart_tool/pub/workspace_ref.json'), '{}');
  });

  test(
    'without GNU cp the native copy still carries directory trees',
    () async {
      File(p.join(root.path, _kPackage, 'lib/nested/deep.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('deep\n');
      const IoFileStore files = IoFileStore();
      final ScratchHunkReverter native = ScratchHunkReverter(
        root: root.path,
        package: _kPackage,
        copier: _NoGnuCopier(),
        files: files,
      );
      final Either<Failure, ScratchTree> r = await native.tryRevert(
        _kClockHunk,
      );
      final ScratchTree t = r.getOrElse((Failure f) => fail(f.message));
      made.add(t);

      expect(read(t.path, 'lib/nested/deep.dart'), 'deep\n');
      expect(read(t.path, _kLibRel), contains('DateTime.now()'));
      expect(read(t.path, _kTestRel), 'void main() {}\n');
    },
  );

  test('dispose deletes the copy', () async {
    final ScratchTree t = await revert(_kClockHunk);
    expect(Directory(t.path).existsSync(), isTrue);

    await t.dispose();

    expect(Directory(t.path).existsSync(), isFalse);
    expect(Directory(root.path).existsSync(), isTrue);
  });

  test(
    'a hunk whose added block is absent is a Failure and leaves no copy',
    () async {
      final _TrackingStore store = _TrackingStore();
      final ScratchHunkReverter tracked = ScratchHunkReverter(
        root: root.path,
        package: _kPackage,
        copier: CpTreeCopier(const IoShell(), store),
        files: store,
      );

      final Either<Failure, ScratchTree> r = await tracked.tryRevert(
        _kAbsentHunk,
      );

      expect(r.isLeft(), isTrue);
      expect(store.temps, hasLength(1));
      expect(Directory(store.temps.single).existsSync(), isFalse);
    },
  );

  test(
    'revert throws instead of passing silently on an unmatched hunk',
    () async {
      await expectLater(reverter.revert(_kAbsentHunk), throwsA(anything));
    },
  );

  group('workspace linking', () {
    Future<Either<Failure, ScratchTree>> tryWith(_FaultStore store) =>
        ScratchHunkReverter(
          root: root.path,
          package: _kPackage,
          copier: CpTreeCopier(const IoShell(), store),
          files: store,
        ).tryRevert(_kClockHunk);

    test('the scratch root skips the .git folder and the group folder at the '
        'top level', () async {
      File(p.join(root.path, '.git/config'))
        ..createSync(recursive: true)
        ..writeAsStringSync('[core]\n');
      final ScratchTree t = await revert(_kClockHunk);
      final String container = p.dirname(p.dirname(t.path));

      expect(Directory(p.join(container, '.git')).existsSync(), isFalse);
      expect(
        FileSystemEntity.isLinkSync(p.join(container, 'packages')),
        isFalse,
      );
      expect(Directory(p.join(container, 'packages')).existsSync(), isTrue);
    });

    test('a top-level entry that cannot be linked fails the revert and '
        'removes the scratch root', () async {
      final _FaultStore store = _FaultStore(linkNamed: 'pubspec.yaml');
      File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync('name: r\n');

      final Either<Failure, ScratchTree> r = await tryWith(store);

      expect(
        r.fold((Failure f) => f.message, (ScratchTree _) => 'no failure'),
        'LINK: no link',
      );
      expect(store.temps, hasLength(1));
      expect(Directory(store.temps.single).existsSync(), isFalse);
    });

    test('a sibling package that cannot be linked fails the revert and '
        'removes the scratch root', () async {
      final _FaultStore store = _FaultStore(linkNamed: 'other');
      File(p.join(root.path, 'packages/other/lib/o.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('x');

      final Either<Failure, ScratchTree> r = await tryWith(store);

      expect(
        r.fold((Failure f) => f.message, (ScratchTree _) => 'no failure'),
        'LINK: no link',
      );
      expect(store.temps, hasLength(1));
      expect(Directory(store.temps.single).existsSync(), isFalse);
    });

    test('a failed listing of the repository root fails the revert', () async {
      final _FaultStore store = _FaultStore(listAt: root.path);

      final Either<Failure, ScratchTree> r = await tryWith(store);

      expect(
        r.fold((Failure f) => f.message, (ScratchTree _) => 'no failure'),
        'LIST: no list',
      );
      expect(Directory(store.temps.single).existsSync(), isFalse);
    });

    test('a failed listing of the group folder fails the revert', () async {
      final _FaultStore store = _FaultStore(
        listAt: p.join(root.path, 'packages'),
      );

      final Either<Failure, ScratchTree> r = await tryWith(store);

      expect(
        r.fold((Failure f) => f.message, (ScratchTree _) => 'no failure'),
        'LIST: no list',
      );
      expect(Directory(store.temps.single).existsSync(), isFalse);
    });

    test('a failure to create the group folder fails the revert and removes '
        'the scratch root', () async {
      final _FaultStore store = _FaultStore(dirNamed: 'packages');

      final Either<Failure, ScratchTree> r = await tryWith(store);

      expect(
        r.fold((Failure f) => f.message, (ScratchTree _) => 'no failure'),
        'DIR: no dir',
      );
      expect(Directory(store.temps.single).existsSync(), isFalse);
    });
  });
}
