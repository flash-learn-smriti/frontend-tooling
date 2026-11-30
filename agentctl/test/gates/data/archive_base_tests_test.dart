import 'dart:io';

import 'package:agentctl/src/gates/data/archive_base_tests.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/flutter_shell.dart';

/// A [FlutterShell] that hands each test command's cwd to [onTest] while it
/// runs.
class _ObservedShell extends FlutterShell {
  _ObservedShell(this.onTest) : super(['a']);

  final void Function(String cwd) onTest;

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const {},
    Duration? timeout,
    Settle? settle,
  }) {
    if (executable == 'flutter') onTest(cwd!);
    return super.runWithEnv(
      executable,
      args,
      cwd: cwd,
      env: env,
      timeout: timeout,
      settle: settle,
    );
  }
}

void main() {
  late Fixture f;
  late String extract;

  setUp(() async {
    f = await Fixture.create();
    final scratch = Directory.systemTemp.createTempSync('agentctl_base_');
    addTearDown(() => scratch.deleteSync(recursive: true));
    extract = p.join(scratch.path, 'base-01');
    f.write('pubspec.yaml', 'name: root\nworkspace:\n  - packages/demo\n');
    f.write('packages/demo/test/a_test.dart', '// base a\n');
    f.write('packages/demo/test/b_test.dart', '// base b\n');
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'base']);
  });
  tearDown(() => f.dispose());

  Future<String> head() => f.git(['rev-parse', 'HEAD']);

  test("runAtBase runs each package's files from that package's dir in the "
      'extract (A26)', () async {
    final cwds = <String>[];
    final ws = Workspace(
      f.dir.path,
      _ObservedShell(cwds.add),
      files: const IoFileStore(),
    );

    final runs = await ArchiveBaseTests().runAtBase(ws, await head(), extract, {
      'packages/demo': ['test/a_test.dart'],
      'apps/smriti': ['test/b_test.dart'],
    });

    expect(
      cwds,
      orderedEquals([
        p.join(extract, 'packages/demo'),
        p.join(extract, 'apps/smriti'),
      ]),
    );
    expect(runs.keys, unorderedEquals(['packages/demo', 'apps/smriti']));
    expect(runs['packages/demo']!.tests.map((t) => t.name), ['a']);
  });

  test("the extract holds the base's version of a file changed since "
      '(A26)', () async {
    final base = await head();
    f.write('packages/demo/test/a_test.dart', '// changed since\n');
    await f.git(['commit', '-qam', 'later']);
    f.write('packages/demo/test/b_test.dart', '// uncommitted\n');
    final seen = <String, String>{};
    final ws = Workspace(
      f.dir.path,
      _ObservedShell((cwd) {
        for (final name in ['a', 'b']) {
          seen[name] = File(p.join(cwd, 'test/${name}_test.dart'))
              .readAsStringSync();
        }
      }),
      files: const IoFileStore(),
    );

    await ArchiveBaseTests().runAtBase(ws, base, extract, {
      'packages/demo': ['test/a_test.dart'],
    });

    expect(seen, {'a': '// base a\n', 'b': '// base b\n'});
  });

  test("the workspace's package config and each member's workspace_ref.json "
      'are copied in (A26)', () async {
    f.write('.dart_tool/package_config.json', '{"root": true}');
    f.write('packages/demo/.dart_tool/pub/workspace_ref.json', '{"demo": 1}');
    final seen = <String, String?>{};
    String? read(String path) {
      final file = File(path);
      return file.existsSync() ? file.readAsStringSync() : null;
    }

    final ws = Workspace(
      f.dir.path,
      _ObservedShell((cwd) {
        seen['config'] = read(
          p.join(extract, '.dart_tool/package_config.json'),
        );
        seen['demo'] = read(p.join(cwd, '.dart_tool/pub/workspace_ref.json'));
        seen['smriti'] = read(
          p.join(extract, 'apps/smriti/.dart_tool/pub/workspace_ref.json'),
        );
      }),
      files: const IoFileStore(),
    );

    await ArchiveBaseTests().runAtBase(ws, await head(), extract, {
      'packages/demo': ['test/a_test.dart'],
    });

    expect(seen, {
      'config': '{"root": true}',
      'demo': '{"demo": 1}',
      'smriti': null,
    });
  });

  test(
    'the extract is removed afterwards, also when a run throws (A26)',
    () async {
      var existedDuring = false;
      final ok = Workspace(
        f.dir.path,
        _ObservedShell((_) => existedDuring = Directory(extract).existsSync()),
        files: const IoFileStore(),
      );
      final base = await head();
      final files = {
        'packages/demo': ['test/a_test.dart'],
      };

      await ArchiveBaseTests().runAtBase(ok, base, extract, files);
      expect(existedDuring, isTrue);
      expect(Directory(extract).existsSync(), isFalse);
      expect(File('$extract.tar').existsSync(), isFalse);

      final failing = Workspace(
        f.dir.path,
        _ObservedShell((_) => throw StateError('boom')),
        files: const IoFileStore(),
      );
      await expectLater(
        ArchiveBaseTests().runAtBase(failing, base, extract, files),
        throwsA(isA<StateError>()),
      );
      expect(Directory(extract).existsSync(), isFalse);
    },
  );
}
