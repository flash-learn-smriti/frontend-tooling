import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/secrets.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/data/system_clock.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late Workspace ws;

  final isRoot = Process.runSync('id', ['-u']).stdout.toString().trim() == '0';
  final skipRoot = isRoot ? 'root ignores file modes' : null;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_fs_failures_');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
  });
  tearDown(() async {
    await ws.shell.run('chmod', ['-R', 'u+rwx', dir.path]);
    dir.deleteSync(recursive: true);
  });

  Future<void> chmod(String mode, String path) async {
    final r = await ws.shell.run('chmod', [mode, path]);
    expect(r.ok, isTrue);
  }

  test("the secret scan on an unreadable file throws GateError 'cannot read <path> for the secret scan: <OS message>' (A13)", () async {
    final env = ws.abs('packages/core/env/.env.dev');
    File(env)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('API_KEY=abcdefghijklmnop\n');
    expect(SecretSet.load(ws, environment: const {}).find('abcdefghijklmnop'), [
      'API_KEY',
    ]);
    await chmod('000', env);
    expect(
      () => SecretSet.load(ws, environment: const {}),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          'cannot read $env for the secret scan: Permission denied',
        ),
      ),
    );
  }, skip: skipRoot);

  test('flutterSdkProblem on a cache the process cannot write names the problem as today (A13)', () async {
    final root = dir.path;
    File(p.join(root, 'bin', 'flutter'))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('');
    final cache = p.join(root, 'bin', 'cache');
    Directory(p.join(cache, 'dart-sdk')).createSync(recursive: true);
    expect(flutterSdkProblem(root, files: const IoFileStore()), isNull);
    await chmod('555', cache);
    expect(
      flutterSdkProblem(root, files: const IoFileStore()),
      'bin/cache is not writable',
    );
  }, skip: skipRoot);

  test(
    'readJson of a directory path is read as missing without throwing (A13)',
    () {
      final path = p.join(dir.path, 'state.json');
      Directory(path).createSync();
      expect(
        readJson<int>(
          path,
          (j) => (j['n']! as num).toInt(),
          files: const IoFileStore(),
          clock: const SystemClock(),
        ),
        isNull,
      );
    },
  );

  test("Workspace.read of a missing file throws GateError '<path>: No such file or directory' (A13)", () {
    expect(
      () => ws.read('nope/missing.txt'),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          '${ws.abs('nope/missing.txt')}: No such file or directory',
        ),
      ),
    );
  });
}
