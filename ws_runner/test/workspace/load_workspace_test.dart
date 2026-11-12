import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

void main() {
  late Directory root;

  void write(String path, String content) {
    final file = File(p.join(root.path, path))..createSync(recursive: true);
    file.writeAsStringSync(content);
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
    final members = loadWorkspace(root.path);
    expect(members.map((m) => m.name), ['zeta', 'alpha', 'runner']);
    expect(members.map((m) => m.dir), [
      'packages/zeta',
      'packages/alpha',
      'tool/runner',
    ]);
  });

  test("sets isFlutter, hasTests, hasBuildRunner and hasL10n from each "
      "member's files", () {
    final byName = {for (final m in loadWorkspace(root.path)) m.name: m};
    final zeta = byName['zeta']!;
    expect(
      [zeta.isFlutter, zeta.hasTests, zeta.hasBuildRunner, zeta.hasL10n],
      [true, true, true, true],
    );
    final alpha = byName['alpha']!;
    expect(
      [alpha.isFlutter, alpha.hasTests, alpha.hasBuildRunner, alpha.hasL10n],
      [false, false, false, false],
    );
  });

  test('workspaceDeps holds only other members named in dependencies or '
      'dev_dependencies', () {
    final byName = {for (final m in loadWorkspace(root.path)) m.name: m};
    expect(byName['zeta']!.workspaceDeps, {'alpha'});
    expect(byName['alpha']!.workspaceDeps, {'runner'});
    expect(byName['runner']!.workspaceDeps, isEmpty);
  });

  test('testMembers keeps every member with a test/ dir, tool/ ones '
      'included, sorted by name (D11)', () {
    final result = testMembers(loadWorkspace(root.path));
    expect(result.map((m) => m.name), ['runner', 'zeta']);
  });
}
