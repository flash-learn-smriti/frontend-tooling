import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const Set<String> _kGenClosure = <String>{
  'bin/gen.dart',
  'lib/src/gates/domain/gen.dart',
};

final RegExp _kDirective = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

Set<String> _closure(String entry) {
  final Set<String> seen = <String>{};
  final List<String> todo = <String>[entry];
  while (todo.isNotEmpty) {
    final String file = todo.removeLast();
    if (!seen.add(file)) {
      continue;
    }
    for (final RegExpMatch m in _kDirective.allMatches(
      File(file).readAsStringSync(),
    )) {
      final String uri = m[1]!;
      if (uri.startsWith('dart:')) {
        continue;
      }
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

// lint-allow: smriti/test-mirror — bin/gen.dart entry closure and agent prompt pointers
void main() {
  test('bin/gen.dart compiles none of agentctl beyond the gen command', () {
    expect(_closure('bin/gen.dart'), _kGenClosure);
  });

  test('agents are pointed at bin/gen.dart, never at agentctl.dart gen', () {
    final List<String> sources = <String>[
      'AGENTS.md',
      'hooks/pre_bash.sh',
      'lib/src/agents/domain/brief_fragments.dart',
      for (final FileSystemEntity f in Directory('prompts').listSync())
        if (f.path.endsWith('.md')) f.path,
    ];
    for (final String f in sources) {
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
    final Directory root = Directory.systemTemp.createTempSync('gen_entry');
    addTearDown(() => root.deleteSync(recursive: true));
    File(p.join(root.path, 'packages/demo/pubspec.yaml'))
      ..createSync(recursive: true)
      ..writeAsStringSync('name: demo\n');
    final ProcessResult r = await Process.run(
      Platform.resolvedExecutable,
      <String>['run', p.join(Directory.current.path, 'bin/gen.dart'), 'demo'],
      workingDirectory: root.path,
    );
    expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
    expect(r.stdout, contains('packages/demo has nothing to generate'));
  });
}
