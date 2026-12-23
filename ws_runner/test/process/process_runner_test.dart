import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory work;

  setUp(() => work = Directory.systemTemp.createTempSync('proc_runner'));
  tearDown(() => work.deleteSync(recursive: true));

  ProcessResult probe({required bool explicit}) {
    final String script = '${work.path}/probe.dart';
    File(script).writeAsStringSync("""
import 'dart:io';

import 'package:ws_runner/ws_runner.dart';

Future<void> main() async {
  final ProcessOutput e = await const IoProcessRunner().run(
    '${Platform.isWindows ? 'cmd' : '/usr/bin/env'}',
    <String>[if (Platform.isWindows) ...['/c', 'set']],
    workingDirectory: Directory.current.path,
    environment: ${explicit ? "<String, String>{'WS_BUILD_HASH': 'x', 'PATH': Platform.environment['PATH']!, 'KEEP_ME': 'y'}" : 'null'},
  );
  print('HAS_HASH=' + e.output.contains('WS_BUILD_HASH').toString());
  print('HAS_KEEP=' + e.output.contains('KEEP_ME=y').toString());
}
""");
    return Process.runSync(
      Platform.resolvedExecutable,
      <String>[
        '--packages=${Directory.current.parent.path}/.dart_tool/package_config.json',
        script,
      ],
      workingDirectory: work.path,
      environment: <String, String>{'WS_BUILD_HASH': 'abc123'},
    );
  }

  test('children do not inherit WS_BUILD_HASH', () {
    final ProcessResult r = probe(explicit: false);
    expect(r.stdout, contains('HAS_HASH=false'), reason: '${r.stderr}');
  });

  test('an explicit environment is stripped of WS_BUILD_HASH', () {
    final ProcessResult r = probe(explicit: true);
    expect(r.stdout, contains('HAS_HASH=false'), reason: '${r.stderr}');
    expect(r.stdout, contains('HAS_KEEP=true'));
  });
}
