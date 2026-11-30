import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

import '_fixture.dart';

/// A `flutter test` call the [GateShell] saw.
class FlutterCall {
  FlutterCall(this.package, this.args, this.env);

  /// The package directory the run was in, workspace-relative.
  final String package;
  final List<String> args;
  final Map<String, String> env;

  bool get coverage => args.contains('--coverage');
}

/// Real git; `flutter test` answers from [failing] and writes [lcov] when it
/// is asked for coverage; every other tool succeeds without running.
class GateShell implements Shell {
  GateShell(this.root);

  final String root;

  /// Package dir → the test names that fail in it ('' for a build failure).
  final failing = <String, List<String>>{};

  /// Package dir → the `lcov.info` a `--coverage` run writes there.
  final lcov = <String, String>{};
  final flutter = <FlutterCall>[];

  /// The `dart test` runs of a package without the Flutter SDK.
  final dartTests = <FlutterCall>[];

  /// The package dirs `dart analyze --fatal-infos` ran in, and the ones where
  /// it reports a problem.
  final analyzed = <String>[];
  final analyzeFails = <String>{};
  final others = <(String, List<String>)>[];

  /// The most `flutter test` / `dart test` runs in flight at once.
  int peakConcurrent = 0;
  int _inFlight = 0;

  List<String> get packagesRun => [for (final c in flutter) c.package];

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const {},
    Duration? timeout,
    Settle? settle,
  }) async {
    if (executable == 'git') {
      return const IoShell().runWithEnv(executable, args, cwd: cwd, env: env);
    }
    final dir = p.relative(cwd ?? root, from: root).replaceAll(r'\', '/');
    if (executable == 'dart' && args.first == 'analyze') {
      analyzed.add(dir);
      return analyzeFails.contains(dir)
          ? const ProcResult(1, 'info - lint - lib/a.dart', '')
          : const ProcResult(0, '', '');
    }
    final isDartTest = executable == 'dart' && args.first == 'test';
    if (executable != 'flutter' && !isDartTest) {
      others.add((executable, args));
      return const ProcResult(0, '', '');
    }
    (isDartTest ? dartTests : flutter).add(FlutterCall(dir, args, env));
    _inFlight++;
    if (_inFlight > peakConcurrent) peakConcurrent = _inFlight;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    _inFlight--;
    if (args.contains('--coverage') && lcov.containsKey(dir)) {
      File(p.join(root, dir, 'coverage', 'lcov.info'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(lcov[dir]!);
    }
    for (final a in args) {
      if (isDartTest && a.startsWith('--coverage-path=') && lcov[dir] != null) {
        File(p.join(root, dir, a.substring('--coverage-path='.length)))
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(lcov[dir]!);
      }
    }
    final failures = failing[dir];
    final names = failures ?? ['${p.basename(dir)} works'];
    final events = [
      {
        'type': 'suite',
        'suite': {'id': 0, 'path': 'test/x_test.dart'},
      },
      for (final (i, n) in names.indexed) ...[
        {
          'type': 'testStart',
          'test': {'id': i + 1, 'name': n, 'suiteID': 0},
        },
        {
          'type': 'testDone',
          'testID': i + 1,
          'result': failures == null ? 'success' : 'failure',
        },
      ],
    ];
    return ProcResult(
      failures == null ? 0 : 1,
      events.map(jsonEncode).join('\n'),
      '',
    );
  }
}

/// A committed workspace: `core`, `demo` (needs core), `smriti` (needs demo),
/// `other` (needs nothing) and `notest` (no test/ directory), plus the shared
/// inputs and the `tool/agentctl` member the gate never tests.
class GateWorkspace {
  GateWorkspace._(this.dir, this.shell, this.ws);

  static Future<GateWorkspace> create() async {
    final dir = Directory.systemTemp.createTempSync('gate_workspace_');
    final shell = GateShell(dir.path);
    final g = GateWorkspace._(
      dir,
      shell,
      Workspace(dir.path, shell, files: const IoFileStore()),
    );
    g.write(
      'pubspec.yaml',
      'name: frontend\nworkspace:\n'
          '  - packages/core\n  - packages/demo\n  - packages/other\n'
          '  - packages/notest\n  - apps/smriti\n  - tool/agentctl\n',
    );
    g.write('pubspec.lock', '# lock\n');
    g.write('analysis_options.yaml', 'include: x\n');
    g.write('apps/smriti/assets/fonts/f.ttf', 'font');
    g.write('tool/agentctl/config.yaml', 'steps_per_day: 10\n');
    g.write('tool/agentctl/pubspec.yaml', 'name: agentctl\n');
    g.write('tool/agentctl/test/a_test.dart', '// agentctl\n');
    g.package('core');
    g.package('demo', deps: ['core']);
    g.package('other');
    g.package('notest', tests: false);
    g.package('smriti', dir: 'apps', deps: ['demo']);
    await g.git(['init', '-q', '-b', 'main']);
    await g.git(['config', 'user.email', 't@t']);
    await g.git(['config', 'user.name', 'Tester']);
    // A developer's git config must not change what the diff parsers read.
    await g.git(['config', 'diff.mnemonicprefix', 'true']);
    await g.commit('base');
    return g;
  }

  final Directory dir;
  final GateShell shell;
  final Workspace ws;

  void write(String rel, String content) => ws.write(rel, content);

  void package(
    String name, {
    String dir = 'packages',
    List<String> deps = const [],
    bool tests = true,
  }) {
    write(
      '$dir/$name/pubspec.yaml',
      'name: $name\n'
          '${deps.isEmpty ? '' : 'dependencies:\n${deps.map((d) => '  $d: any\n').join()}'}'
          '$flutterPackageDeps',
    );
    write('$dir/$name/lib/$name.dart', 'int $name() => 1;\n');
    if (tests) write('$dir/$name/test/${name}_test.dart', '// $name\n');
  }

  Future<String> git(List<String> args) async {
    final r = await ws.git(args);
    if (!r.ok) throw StateError('git $args: ${r.output}');
    return r.stdout.trim();
  }

  Future<String> commit(String message) async {
    await git(['add', '-A']);
    await git(['commit', '-q', '-m', message]);
    return git(['rev-parse', 'HEAD']);
  }

  void dispose() => dir.deleteSync(recursive: true);
}
