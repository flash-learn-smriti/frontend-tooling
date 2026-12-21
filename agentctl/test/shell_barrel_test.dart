import 'dart:io';

import 'package:test/test.dart';

// lint-allow: smriti/test-mirror — repo-wide ban on the deleted shell barrel
void main() {
  test('the shell barrel is deleted', () {
    expect(File('lib/src/shell.dart').existsSync(), isFalse);
  });

  test('no file imports the shell barrel', () {
    final RegExp barrel = RegExp(
      r'''['"](package:agentctl/src/|(\.\./|\./)*)shell\.dart['"]''',
    );
    final List<String> offenders = <String>[];
    for (final String dir in <String>['lib', 'bin', 'test']) {
      for (final FileSystemEntity f in Directory(
        dir,
      ).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) {
          continue;
        }
        if (f.path.endsWith('shell_barrel_test.dart')) {
          continue;
        }
        if (f.path.endsWith('workspace/domain/shell.dart')) {
          continue;
        }
        for (final RegExpMatch m in barrel.allMatches(f.readAsStringSync())) {
          final String spec = m.group(0)!;
          if (spec.contains('package:') ||
              File('${f.parent.path}/${spec.substring(1, spec.length - 1)}')
                  .absolute
                  .uri
                  .normalizePath()
                  .path
                  .endsWith('lib/src/shell.dart')) {
            offenders.add(f.path);
          }
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
