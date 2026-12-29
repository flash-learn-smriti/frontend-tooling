import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/secrets.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/posix_only.dart';

// lint-allow: smriti/test-mirror — filesystem failure paths across secrets, state, workspace and sdk modules
void main() {
  late Directory dir;
  late Workspace ws;

  final bool isRoot =
      !Platform.isWindows &&
      Process.runSync('id', <String>['-u']).stdout.toString().trim() == '0';
  final String? skipRoot =
      posixOnly('file modes are POSIX-only') ??
      (isRoot ? 'root ignores file modes' : null);
  final String missingUnderFile = Platform.isWindows
      ? 'The system cannot find the path specified'
      : 'No such file or directory';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_fs_failures_');
    ws = Workspace(dir.path, const IoShell(), files: const IoFileStore());
  });
  tearDown(() async {
    if (!Platform.isWindows) {
      await ws.shell.run('chmod', <String>['-R', 'u+rwx', dir.path]);
    }
    dir.deleteSync(recursive: true);
  });

  Future<void> chmod(String mode, String path) async {
    final ProcResult r = await ws.shell.run('chmod', <String>[mode, path]);
    expect(r.ok, isTrue);
  }

  test(
    'the secret manifest unreadable throws a GateError naming its path (A13)',
    () async {
      final String manifest = ws.abs('secretspec.toml');
      File(manifest).writeAsStringSync(
        '[profiles.default]\n'
        'API_KEY = { description = "api", required = true }\n',
      );
      ProcResult fakeExport(List<String> args, String cwd) =>
          const ProcResult(0, '{"API_KEY":"abcdefghijklmnop"}', '');
      expect(
        SecretSet.load(
          ws,
          environment: const <String, String>{},
          export: fakeExport,
        ).find('abcdefghijklmnop'),
        <String>['API_KEY'],
      );
      await chmod('000', manifest);
      expect(
        () => SecretSet.load(
          ws,
          environment: const <String, String>{},
          export: fakeExport,
        ),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.message,
            'message',
            contains(manifest),
          ),
        ),
      );
    },
    skip: skipRoot,
  );

  test('flutterSdkProblem on a cache the process cannot write names the problem as today (A13)', () async {
    final String root = dir.path;
    File(p.join(root, 'bin', 'flutter'))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('');
    final String cache = p.join(root, 'bin', 'cache');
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
      final String path = p.join(dir.path, 'state.json');
      Directory(path).createSync();
      expect(
        readJson<int>(
          path,
          (Map<String, Object?> j) => (j['n']! as num).toInt(),
          files: const IoFileStore(),
          clock: const SystemClock(),
        ),
        isNull,
      );
    },
  );

  test("Workspace.read of a missing file throws GateError '<path>: <OS not-found message>' (A13)", () {
    expect(
      () => ws.read('nope/missing.txt'),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          '${ws.abs('nope/missing.txt')}: $missingUnderFile',
        ),
      ),
    );
  });
}
