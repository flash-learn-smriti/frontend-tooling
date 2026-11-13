import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('the shell barrel is deleted', () {
    expect(File('lib/src/shell.dart').existsSync(), isFalse);
  });

  test('no file imports the shell barrel', () {
    final barrel = RegExp(
      r'''['"](package:agentctl/src/|(\.\./|\./)*)shell\.dart['"]''',
    );
    final offenders = <String>[];
    for (final dir in ['lib', 'bin', 'test']) {
      for (final f in Directory(dir).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (f.path.endsWith('shell_barrel_test.dart')) continue;
        if (f.path.endsWith('workspace/domain/shell.dart')) continue;
        for (final m in barrel.allMatches(f.readAsStringSync())) {
          final spec = m.group(0)!;
          // Relative imports resolve inside the file's own folder, so only
          // those that reach lib/src/shell.dart count.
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
