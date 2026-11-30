import 'dart:math';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/native_assets.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../support/function_clock.dart';
import '../../support/recording_shell.dart';

const _build = '.dart_tool/hooks_runner/shared/sqlite3/build';
const _hash =
    '6739a37e0000000000000000000000000000000000000000000000000000abcd';
const _hashes =
    '/pc/hosted/pub.dev/sqlite3-3.9.1/lib/src/hook/asset_hashes.dart';
const _packageConfig =
    '{"configVersion":2,"packages":[{"name":"sqlite3",'
    '"rootUri":"file:///pc/hosted/pub.dev/sqlite3-3.9.1","packageUri":"lib/"}]}';

String _hashesFile(String hash) =>
    "const hashes = {\n  'libsqlite3.so': 'aaaa',\n"
    "  'libsqlite3mc.x64.linux.so': '$hash',\n  'other.dll': 'bbbb',\n};\n";

void main() {
  late MemoryFileStore files;
  late RecordingShell shell;
  late Workspace ws;
  late GitRepository git;

  String? sub(List<String> args) {
    for (var i = 0; i < args.length; i++) {
      if (args[i] == '-c') {
        i++;
      } else if (!args[i].startsWith('-')) {
        return args[i];
      }
    }
    return null;
  }

  setUp(() {
    files = MemoryFileStore();
    shell = RecordingShell();
    shell.onCall(
      (exe, args) => exe == 'git',
      (args) => switch (sub(args)) {
        'worktree' => const ProcResult(0, 'worktree /main\n', ''),
        'rev-parse' => const ProcResult(0, '/main/.git\n', ''),
        _ => const ProcResult(1, '', ''),
      },
    );
    ws = Workspace('/w', shell, files: files);
    git = GitRepository(
      ws,
      InfraRetry(clock: FunctionClock(DateTime.now, (_) async {})),
    );
  });

  void lockedFixture() {
    files.write('/w/.dart_tool/package_config.json', _packageConfig);
    files.write(_hashes, _hashesFile(_hash));
  }

  test(
    'seeds nothing when the worktree holds the locked sqlite3mc download (A21)',
    () async {
      lockedFixture();
      files.write('/w/$_build/download-6739a37e/libsqlite3mc.so', 'w');
      files.write('/main/$_build/download-6739a37e/other.so', 'm');
      await seedNativeAssets(ws, git);
      expect(files.exists('/w/$_build/download-6739a37e/other.so'), isFalse);
      expect(
        files.exists('/w/$_build/download-6739a37e/libsqlite3mc.so'),
        isTrue,
      );
    },
  );

  test("copies the main checkout's cache when the worktree has only stale downloads (A21)", () async {
    lockedFixture();
    files.write('/w/$_build/download-b1772918/libsqlite3.so', 'old');
    files.write('/main/$_build/download-6739a37e/libsqlite3mc.so', 'mc');
    await seedNativeAssets(ws, git);
    expect(
      files.exists(ws.abs('$_build/download-6739a37e/libsqlite3mc.so')),
      isTrue,
    );
  });

  test('throws the seed GateError when no checkout holds the locked sqlite3mc download (A21)', () async {
    lockedFixture();
    files.write('/w/$_build/download-b1772918/libsqlite3.so', 'old');
    files.write('/main/$_build/download-b1772918/libsqlite3.so', 'old');
    await expectLater(
      seedNativeAssets(ws, git),
      throwsA(
        isA<GateError>().having(
          (e) => e.message,
          'message',
          startsWith('no native-asset cache to seed the sandbox from'),
        ),
      ),
    );
  });

  test(
    'keeps the any-download check when there is no package_config.json (A21)',
    () async {
      files.write('/w/$_build/download-b1772918/libsqlite3.so', 'old');
      files.write('/main/$_build/download-zzzz/extra.so', 'x');
      await seedNativeAssets(ws, git);
      expect(files.exists('/w/$_build/download-zzzz/extra.so'), isFalse);
    },
  );

  test('sqlite3mcDownload names download-<first 8 hex> for any libsqlite3mc.x64.linux.so hash (property)', () {
    files.write('/w/.dart_tool/package_config.json', _packageConfig);
    final random = Random(7);
    const hex = '0123456789abcdef';
    for (var i = 0; i < 200; i++) {
      final hash = List.generate(64, (_) => hex[random.nextInt(16)]).join();
      files.write(_hashes, _hashesFile(hash));
      expect(
        sqlite3mcDownload(files, '/w'),
        endsWith('download-${hash.substring(0, 8)}/libsqlite3mc.so'),
      );
    }
  });

  test(
    'sqlite3mcDownload is null when asset_hashes.dart cannot be read (A21)',
    () {
      files.write('/w/.dart_tool/package_config.json', _packageConfig);
      expect(sqlite3mcDownload(files, '/w'), isNull);
    },
  );
}
