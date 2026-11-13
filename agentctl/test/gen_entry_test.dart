import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// The files `bin/gen.dart` may compile: codegen must run while a step has
/// left the rest of agentctl referencing parts it has not generated yet, so
/// it shares no file with agentctl — any shared one may be the step's.
const _genClosure = {'bin/gen.dart', 'lib/src/gates/domain/gen.dart'};

final _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// Package-relative paths of agentctl's own files [entry] compiles.
Set<String> _closure(String entry) {
  final seen = <String>{};
  final todo = [entry];
  while (todo.isNotEmpty) {
    final file = todo.removeLast();
    if (!seen.add(file)) continue;
    for (final m in _directive.allMatches(File(file).readAsStringSync())) {
      final uri = m[1]!;
      if (uri.startsWith('dart:')) continue;
      if (uri.startsWith('package:agentctl/')) {
        todo.add(
          p.posix.join('lib', uri.substring('package:agentctl/'.length)),
        );
      } else if (!uri.startsWith('package:')) {
        todo.add(p.posix.normalize(p.posix.join(p.posix.dirname(file), uri)));
      }
    }
  }
  return seen;
}

void main() {
  test('bin/gen.dart compiles none of agentctl beyond the gen command', () {
    expect(_closure('bin/gen.dart'), _genClosure);
  });

  test('agents are pointed at bin/gen.dart, never at agentctl.dart gen', () {
    final sources = [
      'AGENTS.md',
      'hooks/pre_bash.sh',
      'lib/src/agents/domain/brief_fragments.dart',
      for (final f in Directory('prompts').listSync())
        if (f.path.endsWith('.md')) f.path,
    ];
    for (final f in sources) {
      expect(
        File(f).readAsStringSync(),
        isNot(contains('agentctl.dart gen')),
        reason: f,
      );
    }
    expect(
      File('hooks/pre_bash.sh').readAsStringSync(),
      contains('tool/agentctl/bin/gen.dart'),
    );
  });

  test('bin/gen.dart reports a package with nothing to generate', () async {
    final root = Directory.systemTemp.createTempSync('gen_entry');
    addTearDown(() => root.deleteSync(recursive: true));
    File(p.join(root.path, 'packages/demo/pubspec.yaml'))
      ..createSync(recursive: true)
      ..writeAsStringSync('name: demo\n');
    final r = await Process.run(Platform.resolvedExecutable, [
      'run',
      p.join(Directory.current.path, 'bin/gen.dart'),
      'demo',
    ], workingDirectory: root.path);
    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
    expect(r.stdout, contains('packages/demo has nothing to generate'));
  });
}
