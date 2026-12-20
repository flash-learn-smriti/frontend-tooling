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
  FakeRunner({this.fail = const <String>{}});
  final Set<String> fail;
  final List<Call> calls = <Call>[];

  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    required String workingDirectory,
    Map<String, String>? environment,
  }) async {
    calls.add(Call(arguments, workingDirectory));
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
  }) async {
    final FakeRunner r = FakeRunner(fail: fail);
    final StringBuffer out = StringBuffer();
    final int code = await runCodegen(
      CodegenOptions(
        root: root,
        env: e,
        cores: 8,
        force: force,
        host: kFixtureHost,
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
    expect((await go()).$2.calls, hasLength(2));
    final File generated = File(p.join(root, 'packages/feat/lib/a.${'g'}.dart'))
      ..writeAsStringSync('g');
    expect((await go()).$2.calls, hasLength(2));
    generated.deleteSync();
    expect((await go()).$2.calls, hasLength(2));
    env('dev', 'K=2');
    expect((await go()).$2.calls, hasLength(2));
    expect((await go()).$2.calls, isEmpty);
    expect((await go(force: true)).$2.calls, hasLength(2));
  });

  test('keeps a separate stamp per ENV (A11)', () async {
    await go();
    expect((await go(e: 'prod')).$2.calls, hasLength(2));
    expect((await go()).$2.calls, isEmpty);
    expect((await go(e: 'prod')).$2.calls, isEmpty);
  });

  test("starts a dependent's build_runner only after its dependency's, "
      'and skips it when that failed (A10)', () async {
    final (_, FakeRunner r, _) = await go();
    expect(p.basename(r.calls.first.dir), 'core');
    final (int code, FakeRunner r2, _) = await go(
      force: true,
      fail: <String>{'core'},
    );
    expect(code, 1);
    expect(r2.calls.map((Call c) => p.basename(c.dir)), <String>['core']);
  });

  test('passes --define=envied_generator:envied=path=env/.env.<ENV> to '
      'build_runner (A11)', () async {
    final (_, FakeRunner r, _) = await go(e: 'prod');
    expect(r.calls.first.arguments, <String>[
      'run',
      'build_runner',
      'build',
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
    final List<Call> feat = r.calls
        .where((Call c) => p.basename(c.dir) == 'feat')
        .toList();
    expect(feat, hasLength(2));
    expect(feat.last.arguments.take(1), <String>['format']);
    expect(
      feat.last.arguments.skip(1),
      // lint-allow: smriti/unordered-matchers — the paths come from a set; format takes them in any order
      unorderedEquals(<dynamic>[module, config]),
    );
    expect(
      r.calls.where((Call c) => p.basename(c.dir) == 'core'),
      hasLength(1),
    );
  });

  test('writes the stamp only after a successful run', () async {
    await go(fail: <String>{'core'});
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
}
