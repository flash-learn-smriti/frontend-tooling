import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/cp_tree_copier.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../support/recording_shell.dart';

void main() {
  late Directory tmp;
  late String root;
  late String to;
  late RecordingShell shell;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('agentctl_cp_');
    root = p.join(tmp.path, 'worktree');
    to = p.join(tmp.path, 'scratch');
    Directory(root).createSync(recursive: true);
    shell = RecordingShell();
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  Future<Either<Failure, Unit>> copy(List<String> rels) =>
      CpTreeCopier(shell, const IoFileStore()).copy(root, rels, to);

  List<List<String>> cpCalls() => <List<String>>[
    for (final (String exe, List<dynamic> args) in shell.calls)
      if (exe == 'cp') args.cast<String>(),
  ];

  List<String> pathsOf(List<String> args) =>
      args.sublist(args.indexOf('--') + 1);

  test('runs GNU cp directly, not through sh, from the root', () async {
    await copy(<String>['lib/a.dart', 'pubspec.yaml']);

    expect(shell.calls.map(((String, List<dynamic>) c) => c.$1), <String>[
      'cp',
    ]);
    expect(shell.cwds, <String?>[root]);
  });

  test('archives and reflinks when available, never hardlinks', () async {
    await copy(<String>['lib/a.dart', 'has space/-odd.dart']);

    final List<String> args = cpCalls().single;
    expect(args.sublist(0, 6), <String>[
      '-a',
      '--reflink=auto',
      '--parents',
      '-t',
      to,
      '--',
    ]);
    expect(
      args.where(
        (String a) =>
            a == '--link' ||
            a.startsWith('--link=') ||
            RegExp(r'^-[a-zA-Z]*l[a-zA-Z]*$').hasMatch(a),
      ),
      isEmpty,
    );
    expect(pathsOf(args), <String>['lib/a.dart', 'has space/-odd.dart']);
  });

  test('creates the destination directory before cp runs', () async {
    bool destinationExisted = false;
    shell.onCall((String exe, List<String> args) => exe == 'cp', (
      List<String> args,
    ) {
      destinationExisted = Directory(to).existsSync();
      return const ProcResult(0, '', '');
    });

    await copy(<String>['lib/a.dart']);

    expect(destinationExisted, isTrue);
  });

  test(
    'splits 1200 paths into 3 cp calls, keeping order and coverage',
    () async {
      final List<String> rels = <String>[
        for (int i = 0; i < 1200; i++) 'pkg/lib/f$i.dart',
      ];

      final Either<Failure, Unit> result = await copy(rels);

      expect(result.getRight().toNullable(), unit);
      final List<List<String>> calls = cpCalls();
      expect(calls, hasLength(3));
      for (final List<String> args in calls) {
        expect(pathsOf(args).length, lessThanOrEqualTo(500));
      }
      expect(calls.expand(pathsOf), rels);
    },
  );

  test('a non-zero cp exit is a Left carrying the process failure', () async {
    shell.on(
      (String exe, List<String> args) => exe == 'cp',
      const ProcResult(1, '', 'cp: boom'),
    );

    final Either<Failure, Unit> result = await copy(<String>['lib/a.dart']);

    expect(
      result.getLeft().toNullable(),
      isA<ProcessFailure>().having(
        (ProcessFailure f) => f.stderr,
        'stderr',
        'cp: boom',
      ),
    );
  });

  test('reports the bulk copy available when cp --version says GNU', () async {
    shell.on(
      (String exe, List<String> args) =>
          exe == 'cp' && args.contains('--version'),
      const ProcResult(0, 'cp (GNU coreutils) 9.12\n', ''),
    );

    expect(await CpTreeCopier(shell, const IoFileStore()).available(), isTrue);
  });

  test('reports the bulk copy unavailable for a non-GNU cp (BSD)', () async {
    shell.on(
      (String exe, List<String> args) =>
          exe == 'cp' && args.contains('--version'),
      const ProcResult(1, '', 'cp: illegal option -- -'),
    );

    expect(await CpTreeCopier(shell, const IoFileStore()).available(), isFalse);
  });

  test(
    'probes cp --version once and reuses the answer for later copies',
    () async {
      shell.on(
        (String exe, List<String> args) =>
            exe == 'cp' && args.contains('--version'),
        const ProcResult(0, 'cp (GNU coreutils) 9.12\n', ''),
      );
      final CpTreeCopier copier = CpTreeCopier(shell, const IoFileStore());

      await copier.available();
      await copier.available();
      await copier.copy(root, <String>['lib/a.dart'], to);

      final List<List<String>> versionCalls = <List<String>>[
        for (final List<String> args in cpCalls())
          if (args.contains('--version')) args,
      ];
      expect(versionCalls, hasLength(1));
    },
  );

  group('with the real GNU cp', () {
    final bool gnu = Platform.isLinux;

    test('a bulk copy is a real copy: a write into the copy never reaches '
        'the source', () async {
      File(p.join(root, 'lib', 'a.dart'))
        ..createSync(recursive: true)
        ..writeAsStringSync('original\n');

      final Either<Failure, Unit> result = await CpTreeCopier(
        const IoShell(),
        const IoFileStore(),
      ).copy(root, <String>['lib/a.dart'], to);

      expect(result.getRight().toNullable(), unit);
      expect(
        File(p.join(to, 'lib', 'a.dart')).readAsStringSync(),
        'original\n',
      );
      File(p.join(to, 'lib', 'a.dart')).writeAsStringSync('changed\n');
      expect(
        File(p.join(root, 'lib', 'a.dart')).readAsStringSync(),
        'original\n',
      );
    }, skip: gnu ? false : 'needs GNU cp');

    test(
      'copies only the listed paths, leaving unlisted build output out',
      () async {
        File(p.join(root, 'lib', 'a.dart'))
          ..createSync(recursive: true)
          ..writeAsStringSync('a\n');
        File(p.join(root, 'build', 'out.dill'))
          ..createSync(recursive: true)
          ..writeAsStringSync('dill\n');

        await CpTreeCopier(
          const IoShell(),
          const IoFileStore(),
        ).copy(root, <String>['lib/a.dart'], to);

        expect(File(p.join(to, 'lib', 'a.dart')).existsSync(), isTrue);
        expect(File(p.join(to, 'build', 'out.dill')).existsSync(), isFalse);
      },
      skip: gnu ? false : 'needs GNU cp',
    );

    test('a listed path that does not exist is a Left, so the caller can fall '
        'back', () async {
      final Either<Failure, Unit> result = await CpTreeCopier(
        const IoShell(),
        const IoFileStore(),
      ).copy(root, <String>['lib/missing.dart'], to);

      expect(
        result.getLeft().toNullable(),
        isA<ProcessFailure>()
            .having((ProcessFailure f) => f.command, 'command', 'cp')
            .having((ProcessFailure f) => f.exitCode, 'exitCode', isNot(0)),
      );
    }, skip: gnu ? false : 'needs GNU cp');
  });
}
