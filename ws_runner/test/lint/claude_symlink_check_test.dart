import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

final class _RecordingFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return File(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return Directory(path);
  }
}

void main() {
  late Directory tmp;
  late String root;

  void agents(String dir) {
    Directory(p.join(root, dir)).createSync(recursive: true);
    File(p.join(root, dir, 'AGENTS.md')).writeAsStringSync('# guide\n');
  }

  void link(String dir, String target) =>
      Link(p.join(root, dir, 'CLAUDE.md')).createSync(target);

  List<String> found() => <String>[
    for (final LintViolation v in claudeSymlinkViolations(root))
      '${v.rule} ${v.path}',
  ];

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('claude_link_');
    root = tmp.path;
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('passes package and app CLAUDE.md files that link to AGENTS.md', () {
    agents('packages/a');
    link('packages/a', 'AGENTS.md');
    agents('apps/app');
    link('apps/app', 'AGENTS.md');
    expect(found(), isEmpty);
  });

  test('passes a member with no CLAUDE.md', () {
    agents('packages/a');
    expect(found(), isEmpty);
  });

  test('flags a CLAUDE.md that is a regular-file copy of AGENTS.md', () {
    agents('packages/search');
    File(p.join(root, 'packages/search/CLAUDE.md'))
        .writeAsStringSync('# guide\n');
    expect(found(), <String>[
      'smriti/claude-symlink packages/search/CLAUDE.md',
    ]);
  });

  test('flags an app CLAUDE.md that is a regular file', () {
    agents('apps/app');
    File(p.join(root, 'apps/app/CLAUDE.md')).writeAsStringSync('x\n');
    expect(found(), <String>['smriti/claude-symlink apps/app/CLAUDE.md']);
  });

  test('flags a symlink that points somewhere other than AGENTS.md', () {
    agents('packages/a');
    File(p.join(root, 'packages/a/OTHER.md')).writeAsStringSync('x\n');
    link('packages/a', 'OTHER.md');
    expect(found(), <String>['smriti/claude-symlink packages/a/CLAUDE.md']);
  });

  test('reports line 1 and a message naming the symlink', () {
    agents('packages/a');
    File(p.join(root, 'packages/a/CLAUDE.md')).writeAsStringSync('x\n');
    final LintViolation v = claudeSymlinkViolations(root).single;
    expect(v.line, 1);
    expect(v.message, contains('symlink'));
    expect(v.severity, LintSeverity.error);
  });

  test('ignores CLAUDE.md files outside packages/* and apps/*', () {
    agents('tool/x');
    File(p.join(root, 'tool/x/CLAUDE.md')).writeAsStringSync('x\n');
    expect(found(), isEmpty);
  });

  test('lists members through the injected HostFiles', () {
    agents('packages/a');
    final _RecordingFiles files = _RecordingFiles();
    expect(claudeSymlinkViolations(root, files: files), isEmpty);
    expect(files.paths, contains(p.join(root, 'packages')));
  });

  test('the workspace itself passes', () {
    final String repo = p.normalize(p.absolute('..'));
    expect(claudeSymlinkViolations(repo), isEmpty);
  });
}
