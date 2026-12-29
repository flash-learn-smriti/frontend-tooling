import 'dart:io';

import 'package:agentctl/src/gates/data/archive_base_tests.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/flutter_shell.dart';

class _ObservedShell extends FlutterShell {
  _ObservedShell(this.onTest) : super(<String>['a']);

  final void Function(String cwd) onTest;

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) {
    if (executable == 'flutter') {
      onTest(cwd!);
    }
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
    final Directory scratch = Directory.systemTemp.createTempSync(
      'agentctl_base_',
    );
    addTearDown(() => scratch.deleteSync(recursive: true));
    extract = p.join(scratch.path, 'base-01');
    f
      ..write('pubspec.yaml', 'name: root\nworkspace:\n  - packages/demo\n')
      ..write('packages/demo/test/a_test.dart', '// base a\n')
      ..write('packages/demo/test/b_test.dart', '// base b\n');
    await f.git(<String>['add', '.']);
    await f.git(<String>['commit', '-q', '-m', 'base']);
  });
  tearDown(() => f.dispose());

  Future<String> head() => f.git(<String>['rev-parse', 'HEAD']);

  test("runAtBase runs each package's files from that package's dir in the "
      'extract (A26)', () async {
    final List<String> cwds = <String>[];
    final Workspace ws = Workspace(
      f.dir.path,
      _ObservedShell(cwds.add),
      files: const IoFileStore(),
    );

    final Map<String, TestRun> runs = await ArchiveBaseTests().runAtBase(
      ws,
      await head(),
      extract,
      <String, List<String>>{
        'packages/demo': <String>['test/a_test.dart'],
        'apps/smriti': <String>['test/b_test.dart'],
      },
    );

    expect(
      cwds,
      orderedEquals(<dynamic>[
        p.posix.join(extract, 'packages/demo'),
        p.posix.join(extract, 'apps/smriti'),
      ]),
    );
    expect(runs.keys, orderedEquals(<dynamic>['packages/demo', 'apps/smriti']));
    expect(
      runs['packages/demo']!.tests.map((TestOutcome t) => t.name),
      <String>['a'],
    );
  });

  test("the extract holds the base's version of a file changed since "
      '(A26)', () async {
    final String base = await head();
    f.write('packages/demo/test/a_test.dart', '// changed since\n');
    await f.git(<String>['commit', '-qam', 'later']);
    f.write('packages/demo/test/b_test.dart', '// uncommitted\n');
    final Map<String, String> seen = <String, String>{};
    final Workspace ws = Workspace(
      f.dir.path,
      _ObservedShell((String cwd) {
        for (final String name in <String>['a', 'b']) {
          seen[name] = File(p.join(cwd, 'test/${name}_test.dart'))
              .readAsStringSync();
        }
      }),
      files: const IoFileStore(),
    );

    await ArchiveBaseTests().runAtBase(
      ws,
      base,
      extract,
      <String, List<String>>{
        'packages/demo': <String>['test/a_test.dart'],
      },
    );

    expect(seen, <String, String>{'a': '// base a\n', 'b': '// base b\n'});
  });

  test("the workspace's package config and each member's workspace_ref.json "
      'are copied in (A26)', () async {
    f
      ..write('.dart_tool/package_config.json', '{"root": true}')
      ..write('packages/demo/.dart_tool/pub/workspace_ref.json', '{"demo": 1}');
    final Map<String, String?> seen = <String, String?>{};
    String? read(String path) {
      final File file = File(path);
      return file.existsSync() ? file.readAsStringSync() : null;
    }

    final Workspace ws = Workspace(
      f.dir.path,
      _ObservedShell((String cwd) {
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

    await ArchiveBaseTests().runAtBase(
      ws,
      await head(),
      extract,
      <String, List<String>>{
        'packages/demo': <String>['test/a_test.dart'],
      },
    );

    expect(seen, <String, String?>{
      'config': '{"root": true}',
      'demo': '{"demo": 1}',
      'smriti': null,
    });
  });

  test(
    'the extract is removed afterwards, also when a run throws (A26)',
    () async {
      bool existedDuring = false;
      final Workspace ok = Workspace(
        f.dir.path,
        _ObservedShell((_) => existedDuring = Directory(extract).existsSync()),
        files: const IoFileStore(),
      );
      final String base = await head();
      final Map<String, List<String>> files = <String, List<String>>{
        'packages/demo': <String>['test/a_test.dart'],
      };

      await ArchiveBaseTests().runAtBase(ok, base, extract, files);
      expect(existedDuring, isTrue);
      expect(Directory(extract).existsSync(), isFalse);
      expect(File('$extract.tar').existsSync(), isFalse);

      final Workspace failing = Workspace(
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
