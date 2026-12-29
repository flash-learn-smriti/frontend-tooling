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

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return File(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return Directory(path);
  }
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
    String? cwdMember,
    HostConfig? host,
    void Function()? onRun,
  }) async {
    final FakeRunner r = FakeRunner(fail: fail, onRun: onRun);
    final StringBuffer out = StringBuffer();
    final int code = await runCodegen(
      CodegenOptions(
        root: root,
        env: e,
        force: force,
        host:
            host ??
            (cwdMember == null
                ? kFixtureHost
                : HostConfig.parse(
                    kFixtureHostYaml.replaceFirst(
                      'codegen:\n',
                      'codegen:\n  cwd_member: $cwdMember\n',
                    ),
                  )),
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

  test('loads tooling.yaml and the workspace through the injected HostFiles when no host is given', () async {
    final _RecordingHostFiles recorder = _RecordingHostFiles();
    await runCodegen(
      CodegenOptions(root: root, env: 'dev', files: recorder),
      runner: FakeRunner(),
      out: StringBuffer(),
    );
    expect(
      recorder.paths,
      containsAll(<String>[
        p.join(root, 'tooling.yaml'),
        p.join(root, 'pubspec.yaml'),
      ]),
    );
  });

  test('reads and writes the stamp through the injected HostFiles', () async {
    final _RecordingHostFiles recorder = _RecordingHostFiles();
    final FakeRunner r = FakeRunner();
    final int code = await runCodegen(
      CodegenOptions(
        root: root,
        env: 'dev',
        host: kFixtureHost,
        files: recorder,
      ),
      runner: r,
      out: StringBuffer(),
    );
    expect(code, 0);
    expect(recorder.paths, contains(p.join(root, 'pubspec.lock')));
    expect(
      recorder.paths,
      contains(p.join(root, '.dart_tool', 'ws_runner', 'codegen.dev.sha256')),
    );
    expect(
      File(p.join(root, '.dart_tool', 'ws_runner', 'codegen.dev.sha256'))
          .existsSync(),
      isTrue,
    );
  });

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
    expect((await go()).$2.calls, isEmpty);
    expect((await go(force: true)).$2.calls, hasLength(1));
  });

  test('an env file changing does not rerun codegen: no env file is '
      'read', () async {
    await go();
    env('dev', 'K=2');
    expect((await go()).$2.calls, isEmpty);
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

  test('runs build_runner with no argument naming envied (A11)', () async {
    final (_, FakeRunner r, _) = await go(e: 'prod');
    expect(r.calls.first.arguments, <String>[
      'run',
      'build_runner',
      'build',
      '--workspace',
      '--delete-conflicting-outputs',
    ]);
    expect(
      r.calls.first.arguments.where((String a) => a.contains('envied')),
      isEmpty,
    );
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
      r.calls.last.arguments.skip(1).map(p.normalize),
      // lint-allow: smriti/unordered-matchers — the paths come from a set; format takes them in any order
      unorderedEquals(<dynamic>[p.normalize(module), p.normalize(config)]),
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

  test('runs with no .env file at all for the ENV', () async {
    final (int code, FakeRunner r, _) = await go(e: 'nope');
    expect(code, 0);
    expect(r.calls, hasLength(1));
  });

  test('a codegen.env_dir in tooling.yaml is ignored, so a missing env file '
      'does not block the build', () async {
    final (int code, FakeRunner r, _) = await go(
      e: 'nope',
      host: HostConfig.parse('codegen:\n  env_dir: packages/core/env\n'),
    );
    expect(code, 0);
    expect(r.calls, hasLength(1));
  });

  test('runs the one workspace build from the cwd member when one is '
      'set, so a later build finds the build cache still warm', () async {
    final (int code, FakeRunner r, _) = await go(cwdMember: 'packages/feat');
    expect(code, 0);
    expect(r.calls, hasLength(1));
    expect(r.calls.single.dir, p.join(root, 'packages/feat'));
    expect(r.calls.single.arguments, contains('--workspace'));
  });

  test('a failing dart format of injectable output exits 1 with its output '
      'and writes no stamp', () async {
    Directory(p.join(root, 'packages/feat/lib/di')).createSync(recursive: true);
    File(p.join(root, 'packages/feat/lib/di/x.module.dart'))
        .writeAsStringSync('m');
    final (int code, FakeRunner r, String out) = await go(
      cwdMember: 'packages/feat',
      fail: <String>{p.basename(root)},
    );
    expect(code, 1);
    expect(r.calls, hasLength(2));
    expect(r.calls.last.arguments.take(1), <String>['format']);
    expect(
      out,
      contains('---------------- output: dart format ----------------'),
    );
    expect(out, contains('CODEGEN FAILED  (dart format exit 1)'));
    expect(
      File(p.join(root, '.dart_tool/ws_runner/codegen.dev.sha256'))
          .existsSync(),
      isFalse,
    );
  });

  test('prints the build line and CODEGEN DONE exactly on success', () async {
    final (int code, _, String out) = await go();
    expect(code, 0);
    expect(
      out,
      'Running build_runner once for 2 packages (--workspace)\n'
      'CODEGEN DONE\n',
    );
  });

  test('counts only members with build_runner in the build line', () async {
    pkg('plain', br: false);
    workspace(<String>['core', 'feat', 'plain']);
    final (int code, _, String out) = await go();
    expect(code, 0);
    expect(
      out.split('\n').first,
      'Running build_runner once for 2 packages (--workspace)',
    );
  });

  test('a failing build_runner prints only the last 80 output lines', () async {
    final StringBuffer out = StringBuffer();
    final int code = await runCodegen(
      CodegenOptions(root: root, env: 'dev', host: kFixtureHost),
      runner: _TailRunner(),
      out: out,
    );
    final String text = '$out';
    expect(code, 1);
    expect(text, contains('line 21\nline 22\n'));
    expect(text, contains('line 100\n\nCODEGEN FAILED  (build_runner exit 2)'));
    expect(text, isNot(contains('line 20\n')));
  });
}

class _TailRunner implements ProcessRunner {
  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    return ProcessOutput(
      2,
      <String>[for (int i = 1; i <= 100; i++) 'line $i'].join('\n'),
    );
  }
}
