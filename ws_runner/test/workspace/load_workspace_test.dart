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
  late Directory root;

  void write(String path, String content) {
    File(p.join(root.path, path))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('ws_runner_test');
    write('pubspec.yaml', '''
name: root
workspace:
  - packages/zeta
  - packages/alpha
  - tool/runner
''');
    write('packages/zeta/pubspec.yaml', '''
name: zeta
dependencies:
  flutter:
    sdk: flutter
  alpha: ^1.0.0
  collection: ^1.0.0
dev_dependencies:
  build_runner: ^2.0.0
''');
    write('packages/zeta/test/a_test.dart', '');
    write('packages/zeta/l10n.yaml', 'arb-dir: lib/l10n\n');
    write('packages/alpha/pubspec.yaml', '''
name: alpha
dev_dependencies:
  runner: ^1.0.0
  test: ^1.0.0
''');
    write('tool/runner/pubspec.yaml', 'name: runner\n');
    write('tool/runner/test/b_test.dart', '');
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('loads every member listed under workspace: with its name and '
      'repo-relative dir', () {
    final List<WorkspaceMember> members = loadWorkspace(root.path);
    expect(members.map((WorkspaceMember m) => m.name), <String>[
      'zeta',
      'alpha',
      'runner',
    ]);
    expect(members.map((WorkspaceMember m) => m.dir), <String>[
      'packages/zeta',
      'packages/alpha',
      'tool/runner',
    ]);
  });

  test('sets isFlutter, hasTests, hasBuildRunner and hasL10n from each '
      "member's files", () {
    final Map<String, WorkspaceMember> byName = <String, WorkspaceMember>{
      for (final WorkspaceMember m in loadWorkspace(root.path)) m.name: m,
    };
    final WorkspaceMember zeta = byName['zeta']!;
    expect(
      <bool>[zeta.isFlutter, zeta.hasTests, zeta.hasBuildRunner, zeta.hasL10n],
      <bool>[true, true, true, true],
    );
    final WorkspaceMember alpha = byName['alpha']!;
    expect(
      <bool>[
        alpha.isFlutter,
        alpha.hasTests,
        alpha.hasBuildRunner,
        alpha.hasL10n,
      ],
      <bool>[false, false, false, false],
    );
  });

  test('workspaceDeps holds only other members named in dependencies or '
      'dev_dependencies', () {
    final Map<String, WorkspaceMember> byName = <String, WorkspaceMember>{
      for (final WorkspaceMember m in loadWorkspace(root.path)) m.name: m,
    };
    expect(byName['zeta']!.workspaceDeps, <String>{'alpha'});
    expect(byName['alpha']!.workspaceDeps, <String>{'runner'});
    expect(byName['runner']!.workspaceDeps, isEmpty);
  });

  test(
    'reads the manifests and member dirs through the injected HostFiles',
    () {
      final _RecordingFiles files = _RecordingFiles();
      loadWorkspace(root.path, files: files);
      expect(
        files.paths,
        containsAll(<String>[
          p.join(root.path, 'pubspec.yaml'),
          p.join(root.path, 'packages/zeta/pubspec.yaml'),
          p.join(root.path, 'packages/zeta/test'),
          p.join(root.path, 'packages/zeta/l10n.yaml'),
        ]),
      );
    },
  );

  test('testMembers keeps every member with a test/ dir, tool/ ones '
      'included, sorted by name (D11)', () {
    final List<WorkspaceMember> result = testMembers(loadWorkspace(root.path));
    expect(result.map((WorkspaceMember m) => m.name), <String>[
      'runner',
      'zeta',
    ]);
  });
}
