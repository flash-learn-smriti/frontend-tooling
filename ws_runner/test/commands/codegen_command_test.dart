import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import '../support/fixture_host.dart';

class Call {
  Call(this.arguments, this.dir);
  final List<String> arguments;
  final String dir;
}

class FakeRunner implements ProcessRunner {
  FakeRunner({this.fail = const <String>{}, this.onRun});
  final Set<String> fail;
  final void Function()? onRun;
  final List<Call> calls = <Call>[];

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add(Call(arguments, workingDirectory));
    onRun?.call();
    // lint-allow: smriti/wall-clock-wait — keeps the fake process busy so overlapping jobs are observable
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return ProcessOutput(
      fail.contains(p.basename(workingDirectory)) ? 1 : 0,
      'out',
    );
  }
}

void main() {
  late Directory tmp;
  late String root;

  void pkg(
    String name, {
    List<String> deps = const <String>[],
    bool br = true,
  }) {
    final Directory dir = Directory(p.join(root, 'packages', name, 'lib'))
      ..createSync(recursive: true);
    File(p.join(dir.path, 'a.dart')).writeAsStringSync('// $name');
    File(p.join(dir.parent.path, 'pubspec.yaml')).writeAsStringSync(
      'name: $name\ndependencies:\n${deps.map((String d) => '  $d: any\n').join()}'
      '${br ? 'dev_dependencies:\n  build_runner: any\n' : ''}',
    );
  }

  void workspace(List<String> names) {
    File(p.join(root, 'pubspec.yaml')).writeAsStringSync(
      'name: root\nworkspace:\n${names.map((String n) => '  - packages/$n\n').join()}',
    );
  }

  void env(String e, [String body = 'K=1']) {
    Directory(p.join(root, 'packages', 'core', 'env'))
        .createSync(recursive: true);
    File(p.join(root, 'packages', 'core', 'env', '.env.$e'))
        .writeAsStringSync(body);
  }

  Future<(int, FakeRunner, String)> go({
    String e = 'dev',
    bool force = false,
    Set<String> fail = const <String>{},
    List<String> cwdMembers = const <String>[],
    void Function()? onRun,
  }) async {
    final FakeRunner r = FakeRunner(fail: fail, onRun: onRun);
    final StringBuffer out = StringBuffer();
    final int code = await runCodegen(
      CodegenOptions(
        root: root,
        env: e,
        force: force,
        host: cwdMembers.isEmpty
            ? kFixtureHost
            : HostConfig.parse(
                kFixtureHostYaml.replaceFirst(
                  'codegen:\n',
                  'codegen:\n  cwd_members: [${cwdMembers.join(', ')}]\n',
                ),
              ),
      ),
      runner: r,
      out: out,
    );
    return (code, r, '$out');
  }

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ws_cg_');
    root = tmp.path;
    pkg('core');
    pkg('feat', deps: <String>['core']);
    workspace(<String>['core', 'feat']);
    File(p.join(root, 'pubspec.lock')).writeAsStringSync('lock');
    env('dev');
    env('prod');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('skips build_runner and prints codegen up to date (dev) when the '
      'stamp matches (A11)', () async {
    await go();
    final (int code, FakeRunner r, String out) = await go();
    expect(code, 0);
    expect(r.calls, isEmpty);
    expect(out, contains('codegen up to date (dev)'));
  });

  test('runs again after an input, a generated file or the env file '
      'changed, or with force (A11)', () async {
    await go();
    File(p.join(root, 'packages/feat/lib/a.dart')).writeAsStringSync('// x');
    expect((await go()).$2.calls, hasLength(1));
    final File generated = File(p.join(root, 'packages/feat/lib/a.${'g'}.dart'))
      ..writeAsStringSync('g');
    expect((await go()).$2.calls, hasLength(1));
    generated.deleteSync();
    expect((await go()).$2.calls, hasLength(1));
    env('dev', 'K=2');
    expect((await go()).$2.calls, hasLength(1));
    expect((await go()).$2.calls, isEmpty);
    expect((await go(force: true)).$2.calls, hasLength(1));
  });

  test('keeps a separate stamp per ENV (A11)', () async {
    await go();
    expect((await go(e: 'prod')).$2.calls, hasLength(1));
    expect((await go()).$2.calls, isEmpty);
    expect((await go(e: 'prod')).$2.calls, isEmpty);
  });

  test('runs build_runner once from the root with --workspace and fails '
      'with its output tail (A10)', () async {
    final (int code, FakeRunner r, _) = await go();
    expect(code, 0);
    expect(r.calls, hasLength(1));
    expect(r.calls.single.dir, root);
    final (int bad, FakeRunner r2, String out) = await go(
      force: true,
      fail: <String>{p.basename(root)},
    );
    expect(bad, 1);
    expect(r2.calls, hasLength(1));
    expect(out, contains('out'));
    expect(out, contains('CODEGEN FAILED'));
  });

  test('passes --define=envied_generator:envied=path=env/.env.<ENV> to '
      'build_runner (A11)', () async {
    final (_, FakeRunner r, _) = await go(e: 'prod');
    expect(r.calls.first.arguments, <String>[
      'run',
      'build_runner',
      'build',
      '--workspace',
      '--delete-conflicting-outputs',
      '--define=envied_generator:envied=path=env/.env.prod',
    ]);
  });

  test('dart-formats injectable output after build_runner, in packages '
      'that have it', () async {
    final Directory di = Directory(p.join(root, 'packages/feat/lib/di'))
      ..createSync(recursive: true);
    final String module = p.join(di.path, 'configure_dependencies.module.dart');
    final String config = p.join(di.path, 'configure_dependencies.config.dart');
    File(module).writeAsStringSync('m');
    File(config).writeAsStringSync('c');
    final (int code, FakeRunner r, _) = await go();
    expect(code, 0);
    expect(r.calls, hasLength(2));
    expect(r.calls.last.arguments.take(1), <String>['format']);
    expect(
      r.calls.last.arguments.skip(1),
      // lint-allow: smriti/unordered-matchers — the paths come from a set; format takes them in any order
      unorderedEquals(<dynamic>[module, config]),
    );
  });

  test('writes the stamp only after a successful run', () async {
    await go(fail: <String>{p.basename(root)});
    final File stamp = File(
      p.join(root, '.dart_tool/ws_runner/codegen.dev.sha256'),
    );
    expect(stamp.existsSync(), isFalse);
    await go();
    expect(stamp.existsSync(), isTrue);
  });

  test(
    'a missing env file exits 1 naming it before any build_runner',
    () async {
      final (int code, FakeRunner r, String out) = await go(e: 'nope');
      expect(code, 1);
      expect(r.calls, isEmpty);
      expect(out, contains('packages/core/env/.env.nope'));
    },
  );

  test('rebuilds each cwd member from its own directory after the workspace '
      'build, and a failure there fails codegen without a stamp', () async {
    final (int code, FakeRunner r, _) = await go(
      cwdMembers: <String>['packages/feat'],
    );
    expect(code, 0);
    expect(r.calls.map((Call c) => c.dir), <String>[
      root,
      p.join(root, 'packages/feat'),
    ]);
    expect(r.calls.first.arguments, contains('--workspace'));
    expect(r.calls.last.arguments, isNot(contains('--workspace')));
    final File stamp = File(
      p.join(root, '.dart_tool/ws_runner/codegen.dev.sha256'),
    )..deleteSync();
    final (int bad, _, String out) = await go(
      cwdMembers: <String>['packages/feat'],
      fail: <String>{'feat'},
    );
    expect(bad, 1);
    expect(out, contains('CODEGEN FAILED'));
    expect(stamp.existsSync(), isFalse);
  });

  test(
    'removes a root lib the build created, and keeps one that existed',
    () async {
      final Directory lib = Directory(p.join(root, 'lib'));
      final (int code, _, _) = await go(
        onRun: () => lib.createSync(recursive: true),
      );
      expect(code, 0);
      expect(lib.existsSync(), isFalse);
      lib.createSync();
      await go(force: true);
      expect(lib.existsSync(), isTrue);
    },
  );
}
