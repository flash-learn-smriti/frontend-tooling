import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

import '_fixture.dart';

class FlutterCall {
  FlutterCall(this.package, this.args, this.env);

  final String package;
  final List<String> args;
  final Map<String, String> env;

  bool get coverage => args.contains('--coverage');
}

class GateShell implements Shell {
  GateShell(this.root);

  final String root;

  final Map<String, List<String>> failing = <String, List<String>>{};

  final Map<String, String> lcov = <String, String>{};
  final List<FlutterCall> flutter = <FlutterCall>[];

  final List<FlutterCall> dartTests = <FlutterCall>[];

  final List<String> analyzed = <String>[];
  final Set<String> analyzeFails = <String>{};
  final List<(String, List<dynamic>)> others = <(String, List<String>)>[];

  int peakConcurrent = 0;
  int _inFlight = 0;

  List<String> get packagesRun => <String>[
    for (final FlutterCall c in flutter) c.package,
  ];

  @override
  Future<ProcResult> run(String executable, List<String> args, {String? cwd}) =>
      runWithEnv(executable, args, cwd: cwd);

  @override
  Future<ProcResult> runWithEnv(
    String executable,
    List<String> args, {
    String? cwd,
    Map<String, String> env = const <String, String>{},
    Duration? timeout,
    Settle? settle,
  }) async {
    if (executable == 'git') {
      return const IoShell().runWithEnv(executable, args, cwd: cwd, env: env);
    }
    final String dir = p
        .relative(cwd ?? root, from: root)
        .replaceAll(r'\', '/');
    if (executable == 'dart' && args.first == 'analyze') {
      analyzed.add(dir);
      return analyzeFails.contains(dir)
          ? const ProcResult(1, 'info - lint - lib/a.dart', '')
          : const ProcResult(0, '', '');
    }
    final bool isDartTest = executable == 'dart' && args.first == 'test';
    if (executable != 'flutter' && !isDartTest) {
      others.add((executable, args));
      return const ProcResult(0, '', '');
    }
    (isDartTest ? dartTests : flutter).add(FlutterCall(dir, args, env));
    _inFlight++;
    if (_inFlight > peakConcurrent) {
      peakConcurrent = _inFlight;
    }
    await Future<void>.value();
    _inFlight--;
    if (args.contains('--coverage') && lcov.containsKey(dir)) {
      File(p.join(root, dir, 'coverage', 'lcov.info'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(lcov[dir]!);
    }
    for (final String a in args) {
      if (isDartTest && a.startsWith('--coverage-path=') && lcov[dir] != null) {
        File(p.join(root, dir, a.substring('--coverage-path='.length)))
          ..parent.createSync(recursive: true)
          ..writeAsStringSync(lcov[dir]!);
      }
    }
    final List<String>? failures = failing[dir];
    final List<String> names = failures ?? <String>['${p.basename(dir)} works'];
    final List<Map<String, Object>> events = <Map<String, Object>>[
      <String, Object>{
        'type': 'suite',
        'suite': <String, Object>{'id': 0, 'path': 'test/x_test.dart'},
      },
      for (final (int i, String n) in names.indexed) ...<Map<String, Object>>[
        <String, Object>{
          'type': 'testStart',
          'test': <String, Object>{'id': i + 1, 'name': n, 'suiteID': 0},
        },
        <String, Object>{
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

class GateWorkspace {
  GateWorkspace._(this.dir, this.shell, this.ws);

  static Future<GateWorkspace> create() async {
    final Directory dir = Directory.systemTemp.createTempSync(
      'gate_workspace_',
    );
    final GateShell shell = GateShell(dir.path);
    final GateWorkspace g =
        GateWorkspace._(
            dir,
            shell,
            Workspace(dir.path, shell, files: const IoFileStore()),
          )
          ..write(
            'pubspec.yaml',
            'name: frontend\nworkspace:\n'
                '  - packages/core\n  - packages/demo\n  - packages/other\n'
                '  - packages/notest\n  - apps/smriti\n  - tool/agentctl\n',
          )
          ..write('pubspec.lock', '# lock\n')
          ..write('analysis_options.yaml', 'include: x\n')
          ..write('apps/smriti/assets/fonts/f.ttf', 'font')
          ..write('tool/agentctl/config.yaml', 'steps_per_day: 10\n')
          ..write('tool/agentctl/pubspec.yaml', 'name: agentctl\n')
          ..write('tool/agentctl/test/a_test.dart', '// agentctl\n')
          ..package('core')
          ..package('demo', deps: <String>['core'])
          ..package('other')
          ..package('notest', tests: false)
          ..package('smriti', dir: 'apps', deps: <String>['demo']);
    await g.git(<String>['init', '-q', '-b', 'main']);
    await g.git(<String>['config', 'user.email', 't@t']);
    await g.git(<String>['config', 'user.name', 'Tester']);
    // ponytail: Pins `diff.mnemonicprefix` in the test repo so a developer's
    // git config cannot change the diff output the parsers read.
    await g.git(<String>['config', 'diff.mnemonicprefix', 'true']);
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
    List<String> deps = const <String>[],
    bool tests = true,
  }) {
    write(
      '$dir/$name/pubspec.yaml',
      'name: $name\n'
          '${deps.isEmpty ? '' : 'dependencies:\n${deps.map((String d) => '  $d: any\n').join()}'}'
          '$kFlutterPackageDeps',
    );
    write('$dir/$name/lib/$name.dart', 'int $name() => 1;\n');
    if (tests) {
      write('$dir/$name/test/${name}_test.dart', '// $name\n');
    }
  }

  Future<String> git(List<String> args) async {
    final ProcResult r = await ws.git(args);
    if (!r.ok) {
      throw StateError('git $args: ${r.output}');
    }
    return r.stdout.trim();
  }

  Future<String> commit(String message) async {
    await git(<String>['add', '-A']);
    await git(<String>['commit', '-q', '-m', message]);
    return git(<String>['rev-parse', 'HEAD']);
  }

  void dispose() => dir.deleteSync(recursive: true);
}
