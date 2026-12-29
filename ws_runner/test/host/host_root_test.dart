import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

class _RecordingFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

void main() {
  late Directory tmp;
  late String repo;
  late String nested;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('host_root');
    repo = p.join(tmp.resolveSymbolicLinksSync(), 'repo');
    nested = p.join(repo, 'a', 'b');
    Directory(p.join(repo, '.git')).createSync(recursive: true);
    Directory(nested).createSync(recursive: true);
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('the git toplevel of the cwd', () {
    expect(
      resolveHostRoot(cwd: nested, environment: const <String, String>{}),
      repo,
    );
  });

  test('a .git file (worktree or submodule) marks the toplevel too', () {
    final String sub = p.join(repo, 'sub');
    Directory(sub).createSync();
    File(p.join(sub, '.git')).writeAsStringSync('gitdir: ../.git\n');
    expect(
      resolveHostRoot(cwd: sub, environment: const <String, String>{}),
      sub,
    );
  });

  test('WS_ROOT overrides the git toplevel', () {
    final String other = p.join(tmp.path, 'other');
    Directory(other).createSync();
    expect(
      resolveHostRoot(
        cwd: nested,
        environment: <String, String>{hostRootEnvironment: other},
      ),
      other,
    );
  });

  test('--root overrides WS_ROOT and may be relative to the cwd', () {
    expect(
      resolveHostRoot(
        override: '..',
        cwd: nested,
        environment: <String, String>{hostRootEnvironment: '/nowhere'},
      ),
      p.join(repo, 'a'),
    );
  });

  test('outside any repository the cwd is the root', () {
    final String plain = p.join(tmp.resolveSymbolicLinksSync(), 'plain');
    Directory(plain).createSync();
    expect(
      resolveHostRoot(cwd: plain, environment: const <String, String>{}),
      plain,
    );
  });

  test('walks the directories through the injected HostFiles', () {
    final _RecordingFiles files = _RecordingFiles();
    expect(
      resolveHostRoot(
        cwd: nested,
        environment: const <String, String>{},
        files: files,
      ),
      repo,
    );
    expect(files.paths, contains(nested));
  });

  test('the root never depends on where ws_runner lives', () {
    expect(
      resolveHostRoot(cwd: repo, environment: const <String, String>{}),
      isNot(contains('ws_runner')),
    );
  });
}
