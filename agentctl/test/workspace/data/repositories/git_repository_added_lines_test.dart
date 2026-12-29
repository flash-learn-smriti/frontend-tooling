import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../_fixture.dart';

void main() {
  late Fixture f;
  late GitRepository git;

  setUp(() async {
    f = await Fixture.create();
    git = GitRepository(f.ws, InfraRetry(clock: const SystemClock()));
  });
  tearDown(() => f.dispose());

  Future<List<String>> added() async => (await git.addedLines('HEAD'))
      .getOrElse((Failure l) => fail('expected Right, got Left: ${l.message}'));

  Future<void> commitAll() async {
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'base']);
  }

  test('addedLines reads every hunk of several files', () async {
    f
      ..write('a.txt', 'a1\na2\na3\na4\na5\n')
      ..write('b.txt', 'b1\nb2\n');
    await commitAll();
    f
      ..write('a.txt', 'a1\nnew-a2\na3\na4\nnew-a5\nextra\n')
      ..write('b.txt', 'first\nb1\nb2\n');

    expect(
      await added(),
      orderedEquals(<dynamic>['new-a2', 'new-a5', 'extra', 'first']),
    );
  });

  test('addedLines ignores the no-newline marker, binaries, deletions and '
      'mode changes', () async {
    f
      ..write('plain.txt', 'one\ntwo')
      ..write('gone.txt', 'bye\nbye\n')
      ..write('mode.sh', 'echo\n');
    File(p.join(f.dir.path, 'bin.dat')).writeAsBytesSync(<int>[0, 1, 2, 3]);
    await commitAll();
    f
      ..write('plain.txt', 'one\ntwo\nthree')
      ..delete('gone.txt');
    File(p.join(f.dir.path, 'bin.dat')).writeAsBytesSync(<int>[0, 9, 9, 9]);
    await Process.run('chmod', <String>['+x', p.join(f.dir.path, 'mode.sh')]);

    expect(await added(), orderedEquals(<dynamic>['two', 'three']));
  });

  test('addedLines treats a rename as removed and added lines', () async {
    f.write('old.txt', 'x\ny\nz\n');
    await commitAll();
    await f.git(<String>['mv', 'old.txt', 'new.txt']);
    f.write('new.txt', 'x\ny\nz\nw\n');

    expect(await added(), orderedEquals(<dynamic>['x', 'y', 'z', 'w']));
  });

  test('addedLines reads hunk headers that carry no line count', () async {
    f.write('one.txt', 'old\n');
    await commitAll();
    f.write('one.txt', 'new\n');

    expect(await added(), orderedEquals(<dynamic>['new']));
  });

  test('addedLines keeps added lines that look like diff markers', () async {
    f.write('m.txt', 'keep\n');
    await commitAll();
    f
      ..write(
        'm.txt',
        'keep\n@@ -1 +1 @@\ndiff --git a/x b/x\n+++ b/evil\n--- a/evil\n',
      )
      ..write('n.txt', 'after\n');

    expect(
      await added(),
      orderedEquals(<dynamic>[
        '@@ -1 +1 @@',
        'diff --git a/x b/x',
        '+++ b/evil',
        '--- a/evil',
        'after',
      ]),
    );
  });
}
