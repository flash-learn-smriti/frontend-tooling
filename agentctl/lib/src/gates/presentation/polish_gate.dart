import 'dart:convert';
import 'dart:io' show Platform;

import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

part 'polish_lint.dart';
part 'polish_gate_snapshot.dart';

class Diagnostic {
  Diagnostic(this.severity, this.code, this.path, this.line, this.message);

  static Diagnostic? parse(String line, String root) {
    final List<String> parts = line.split('|');
    if (parts.length < 8 ||
        !<String>{'INFO', 'WARNING', 'ERROR'}.contains(parts[0])) {
      return null;
    }
    final String path = p.isWithin(root, parts[3])
        ? p.relative(parts[3], from: root).replaceAll(r'\', '/')
        : parts[3];
    return Diagnostic(
      parts[0].toLowerCase(),
      parts[2].toLowerCase(),
      path,
      int.tryParse(parts[4]) ?? 0,
      parts.sublist(7).join('|'),
    );
  }

  final String severity;
  final String code;
  final String path;
  final int line;
  final String message;

  @override
  String toString() => '$severity $code $path:$line $message';
}

Future<List<Diagnostic>> analyze(Workspace ws, List<String> dirs) async {
  final List<Diagnostic> out = <Diagnostic>[];
  for (final String dir in dirs) {
    final ProcResult r = await ws.run('dart', <String>[
      'analyze',
      '--format=machine',
      '.',
    ], cwd: dir);
    for (final String line in const LineSplitter().convert(r.output)) {
      final Diagnostic? d = Diagnostic.parse(line, ws.root);
      if (d != null) {
        out.add(d);
      }
    }
  }
  return out;
}

String windowsScript(String script) => script.endsWith('.sh')
    ? '${script.substring(0, script.length - 3)}.ps1'
    : script;

Future<List<String>> importBoundaryViolations(
  Workspace ws,
  List<String> dirs,
) async {
  final String? script = HostProfile.current.importBoundaries;
  if (script == null) {
    return const <String>[];
  }
  final ProcResult r = Platform.isWindows
      ? await ws.run('pwsh', <String>[
          '-NoLogo',
          '-NoProfile',
          '-File',
          windowsScript(script),
          ...dirs,
        ])
      : await ws.run('zsh', <String>[script, ...dirs]);
  if (r.ok) {
    return const <String>[];
  }
  return <String>[
    for (final String line in const LineSplitter().convert(r.output))
      if (line.trim().isNotEmpty) line.trim(),
  ];
}

Future<List<String>> customLintViolations(
  Workspace ws,
  List<String> dirs,
) async {
  final ProcResult r = await ws.run(
    'dart',
    HostProfile.current.wsArgs(<String>[
      'lint',
      for (final String d in dirs) ...<String>['--file', d],
    ]),
  );
  if (r.ok) {
    return const <String>[];
  }
  final List<String> found = <String>[
    for (final String line in const LineSplitter().convert(r.stdout))
      if (line.startsWith('- ')) line.substring(2),
  ];
  return found.isNotEmpty
      ? found
      : <String>['ws lint failed: ${tail(r.output, 10)}'];
}

String _snapshotFile(StepContext ctx) => p.posix.join(
  '.agent',
  'runs',
  ctx.topic,
  '${ctx.step.id}-polish-snapshot.json',
);

Future<GateResult> polish(StepContext ctx, {bool thenVerify = false}) async {
  final List<String> dirs = ctx.packageDirs;
  ctx.ws.write(
    _snapshotFile(ctx),
    const JsonEncoder.withIndent('  ').convert(testSnapshot(ctx.ws, dirs)),
  );
  await ctx.ws.run('dart', <String>['format', ...dirs]);
  for (final String dir in dirs) {
    await ctx.ws.run('dart', <String>['fix', '--apply'], cwd: dir);
  }
  await ctx.ws.run('dart', <String>['format', ...dirs]);
  final List<String> sync = await agentsSyncViolations(ctx.ws);
  final LintResult lint = await _lint(ctx, sync: sync);
  if (thenVerify && lint.clean) {
    return polishVerify(ctx, lint: lint);
  }
  return _lintVerdict('polish', const <String>[], lint);
}

Map<String, Object?> _loadSnapshot(StepContext ctx) {
  final String snap = _snapshotFile(ctx);
  if (!ctx.ws.exists(snap)) {
    throw GateError('no snapshot — run polish first');
  }
  return jsonDecode(ctx.ws.read(snap)) as Map<String, Object?>;
}

Map<String, Object?> _currentSnapshot(Workspace ws, List<String> dirs) =>
    jsonDecode(jsonEncode(testSnapshot(ws, dirs))) as Map<String, Object?>;

Future<List<String>> _ignoreProblems(StepContext ctx, List<String> dirs) async {
  final List<String> ignores = <String>[
    for (final String line
        in await ctx.gitRepository
            .addedLines(await ctx.base(), dirs: dirs)
            .orThrow())
      if (isIgnoreComment(line)) line.trim(),
  ];
  return ignores.isEmpty
      ? const <String>[]
      : <String>['new ignore comments: ${ignores.join(' | ')}'];
}

Future<List<String>> _formatProblems(Workspace ws, List<String> dirs) async {
  final ProcResult format = await ws.run('dart', <String>[
    'format',
    '--output=none',
    '--set-exit-if-changed',
    ...dirs,
  ]);
  return format.ok
      ? const <String>[]
      : <String>['unformatted: ${tail(format.stdout, 10)}'];
}

Future<TestRun?> _runStepTests(StepContext ctx, String dir) async {
  // ponytail: a package without the Flutter SDK runs its named and touched
  // tests only; agentctl's whole suite takes minutes and belongs to the
  // chain gate.
  final bool flutter = usesFlutter(ctx.ws, dir);
  final List<String> files = flutter
      ? const <String>[]
      : await ctx.touchedTests(dir);
  if (!flutter && files.isEmpty) {
    return null;
  }
  return runFlutterTests(ctx.ws, dir, files);
}

Future<({List<String> failing, Map<String, Object?> details})> _testRuns(
  StepContext ctx,
  List<String> dirs,
) async {
  final List<String> failing = <String>[];
  final Map<String, Object?> details = <String, Object?>{};
  for (final String dir in dirs) {
    final TestRun? run = await _runStepTests(ctx, dir);
    if (run == null || run.allPassed) {
      continue;
    }
    failing.addAll(
      run.compiled
          ? run.failing.map((TestOutcome t) => '$dir: ${t.name}')
          : <String>['$dir: does not compile'],
    );
    details['$dir.output'] = run.rawTail;
  }
  return (failing: failing, details: details);
}

Future<List<String>> _brokenDependents(Workspace ws, List<String> dirs) async {
  final List<String> broken = <String>[];
  for (final Diagnostic d in await analyze(ws, directDependents(ws, dirs))) {
    if (d.severity == 'error') {
      broken.add('$d');
    }
  }
  return broken;
}

Future<GateResult> polishVerify(StepContext ctx, {LintResult? lint}) async {
  final List<String> dirs = ctx.packageDirs;
  final List<String> problems = <String>[
    ...snapshotRegressions(_loadSnapshot(ctx), _currentSnapshot(ctx.ws, dirs)),
    ...await _ignoreProblems(ctx, dirs),
    ...await _formatProblems(ctx.ws, dirs),
  ];

  final ({List<String> failing, Map<String, Object?> details}) tests =
      await _testRuns(ctx, dirs);
  if (tests.failing.isNotEmpty) {
    problems.add('${tests.failing.length} test(s) fail in the step packages');
  }

  final List<String> broken = await _brokenDependents(ctx.ws, dirs);
  if (broken.isNotEmpty) {
    problems.add('${broken.length} error(s) in dependent packages');
  }

  final GateResult result = _lintVerdict(
    'polish-verify',
    problems,
    lint ?? await _lint(ctx, sync: await agentsSyncViolations(ctx.ws)),
  );
  return result.copyWith(
    data: <String, Object?>{
      ...result.data,
      'failing_tests': tests.failing.take(20).toList(),
      if (broken.isNotEmpty) 'dependent_errors': broken.take(20).toList(),
    },
    details: <String, Object?>{...result.details, ...tests.details},
  );
}

String? _packageName(Workspace ws, String dir) {
  final dynamic yaml = loadYaml(ws.read('$dir/pubspec.yaml'));
  return yaml is YamlMap ? '${yaml['name']}' : null;
}

bool _dependsOnAny(YamlMap yaml, Set<String> names) =>
    <String>['dependencies', 'dev_dependencies'].any(
      (String k) =>
          yaml[k] is YamlMap && names.any((yaml[k] as YamlMap).containsKey),
    );

List<String> directDependents(Workspace ws, List<String> dirs) {
  final Set<String> names = <String>{
    for (final String d in dirs) ?_packageName(ws, d),
  };
  final List<String> out = <String>[
    for (final String root in <String>['packages', 'apps'])
      ..._dependentsUnder(ws, root, dirs, names),
  ];
  return out..sort();
}

List<String> _dependentsUnder(
  Workspace ws,
  String root,
  List<String> dirs,
  Set<String> names,
) {
  final String parent = ws.abs(root);
  if (ws.files.type(parent) != EntryType.directory) {
    return const <String>[];
  }
  final List<String> out = <String>[];
  for (final FileEntry d in ws.files.list(parent).orThrow()) {
    if (d.type != EntryType.directory) {
      continue;
    }
    final String dir = '$root/${p.basename(d.path)}';
    if (dirs.contains(dir) || !ws.exists('$dir/pubspec.yaml')) {
      continue;
    }
    final dynamic yaml = loadYaml(ws.read('$dir/pubspec.yaml'));
    if (yaml is YamlMap && _dependsOnAny(yaml, names)) {
      out.add(dir);
    }
  }
  return out;
}
