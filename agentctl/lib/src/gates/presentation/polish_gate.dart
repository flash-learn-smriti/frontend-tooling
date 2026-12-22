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

Map<String, Map<String, Object>> testSnapshot(Workspace ws, List<String> dirs) {
  final Map<String, Map<String, Object>> out = <String, Map<String, Object>>{};
  for (final String dir in dirs) {
    for (final String sub in testDirs) {
      final String test = ws.abs('$dir/$sub');
      if (ws.files.type(test) != EntryType.directory) {
        continue;
      }
      for (final FileEntry f
          in ws.files.list(test, recursive: true).orThrow()) {
        if (f.type != EntryType.file) {
          continue;
        }
        if (!f.path.endsWith('.dart') || isGenerated(f.path)) {
          continue;
        }
        final String src = ws.files.read(f.path).orThrow();
        out[p
            .relative(f.path, from: ws.root)
            .replaceAll(r'\', '/')] = <String, Object>{
          'tests': testDeclarations(src),
          'assertions': assertionCount(src),
        };
      }
    }
  }
  return out;
}

bool _allowsFile(Set<String> allowRemoved, String path) => allowRemoved.any(
  (String e) => e.endsWith('.dart') && (path == e || path.endsWith('/$e')),
);

bool _allowsTest(Set<String> allowRemoved, String declaration) {
  final String name = declaration.substring(declaration.indexOf(': ') + 2);
  return allowRemoved.contains(declaration) || allowRemoved.contains(name);
}

List<String> snapshotRegressions(
  Map<String, Object?> before,
  Map<String, Object?> after, {
  bool allowAdditions = false,
  Set<String> allowRemoved = const <String>{},
}) {
  final List<String> out = <String>[];
  for (final MapEntry<String, Object?>(key: String path, value: Object? old)
      in before.entries) {
    final Object? now = after[path];
    if (now == null) {
      if (!_allowsFile(allowRemoved, path)) {
        out.add('$path was deleted');
      }
      continue;
    }
    final Map<String, Object?> a = old! as Map<String, Object?>;
    final Map<String, Object?> b = now as Map<String, Object?>;
    final List<String> ta = (a['tests']! as List<Object?>).cast<String>();
    final List<String> tb = (b['tests']! as List<Object?>).cast<String>();
    final List<String> removed = ta
        .where((String t) => !tb.contains(t))
        .toList();
    final List<String> excused = _allowsFile(allowRemoved, path)
        ? removed
        : removed.where((String t) => _allowsTest(allowRemoved, t)).toList();
    final List<String> unexcused = removed
        .where((String t) => !excused.contains(t))
        .toList();
    final List<String> added = tb.where((String t) => !ta.contains(t)).toList();
    if (unexcused.isNotEmpty) {
      out.add('$path: removed/renamed ${unexcused.join(', ')}');
    }
    if (added.isNotEmpty && !allowAdditions) {
      out.add('$path: added ${added.join(', ')}');
    }
    final int na = a['assertions']! as int;
    final int nb = b['assertions']! as int;
    if (nb < na && excused.isEmpty && !_allowsFile(allowRemoved, path)) {
      out.add('$path: assertions dropped $na → $nb');
    }
  }
  for (final String path in after.keys) {
    if (!before.containsKey(path) && !allowAdditions) {
      out.add('$path is a new test file');
    }
  }
  return out;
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

Future<GateResult> polishVerify(StepContext ctx, {LintResult? lint}) async {
  final List<String> dirs = ctx.packageDirs;
  final String snap = _snapshotFile(ctx);
  if (!ctx.ws.exists(snap)) {
    throw GateError('no snapshot — run polish first');
  }
  final Map<String, Object?> before =
      jsonDecode(ctx.ws.read(snap)) as Map<String, Object?>;
  final Map<String, Object?> after = jsonDecode(
    jsonEncode(testSnapshot(ctx.ws, dirs)),
  ) as Map<String, Object?>;
  final List<String> problems = snapshotRegressions(before, after);

  final List<String> ignores = <String>[
    for (final String line
        in await ctx.gitRepository
            .addedLines(await ctx.base(), dirs: dirs)
            .orThrow())
      if (isIgnoreComment(line)) line.trim(),
  ];
  if (ignores.isNotEmpty) {
    problems.add('new ignore comments: ${ignores.join(' | ')}');
  }

  final ProcResult format = await ctx.ws.run('dart', <String>[
    'format',
    '--output=none',
    '--set-exit-if-changed',
    ...dirs,
  ]);
  if (!format.ok) {
    problems.add('unformatted: ${tail(format.stdout, 10)}');
  }

  final List<String> failing = <String>[];
  final Map<String, Object?> details = <String, Object?>{};
  for (final String dir in dirs) {
    // ponytail: a package without the Flutter SDK runs its named and touched
    // tests only; agentctl's whole suite takes minutes and belongs to the
    // chain gate.
    final List<String> files = usesFlutter(ctx.ws, dir)
        ? const <String>[]
        : await ctx.touchedTests(dir);
    if (!usesFlutter(ctx.ws, dir) && files.isEmpty) {
      continue;
    }
    final TestRun run = await runFlutterTests(ctx.ws, dir, files);
    if (!run.allPassed) {
      failing.addAll(
        run.compiled
            ? run.failing.map((TestOutcome t) => '$dir: ${t.name}')
            : <String>['$dir: does not compile'],
      );
      details['$dir.output'] = run.rawTail;
    }
  }
  if (failing.isNotEmpty) {
    problems.add('${failing.length} test(s) fail in the step packages');
  }

  final List<String> broken = <String>[];
  for (final Diagnostic d in await analyze(
    ctx.ws,
    directDependents(ctx.ws, dirs),
  )) {
    if (d.severity == 'error') {
      broken.add('$d');
    }
  }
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
      'failing_tests': failing.take(20).toList(),
      if (broken.isNotEmpty) 'dependent_errors': broken.take(20).toList(),
    },
    details: <String, Object?>{...result.details, ...details},
  );
}

List<String> directDependents(Workspace ws, List<String> dirs) {
  String? nameOf(String dir) {
    final dynamic yaml = loadYaml(ws.read('$dir/pubspec.yaml'));
    return yaml is YamlMap ? '${yaml['name']}' : null;
  }

  final Set<String> names = <String>{for (final String d in dirs) ?nameOf(d)};
  final List<String> out = <String>[];
  for (final String root in <String>['packages', 'apps']) {
    final String parent = ws.abs(root);
    if (ws.files.type(parent) != EntryType.directory) {
      continue;
    }
    for (final FileEntry d in ws.files.list(parent).orThrow()) {
      if (d.type != EntryType.directory) {
        continue;
      }
      final String dir = '$root/${p.basename(d.path)}';
      if (dirs.contains(dir) || !ws.exists('$dir/pubspec.yaml')) {
        continue;
      }
      final dynamic yaml = loadYaml(ws.read('$dir/pubspec.yaml'));
      if (yaml is! YamlMap) {
        continue;
      }
      final bool depends = <String>['dependencies', 'dev_dependencies'].any(
        (String k) =>
            yaml[k] is YamlMap && names.any((yaml[k] as YamlMap).containsKey),
      );
      if (depends) {
        out.add(dir);
      }
    }
  }
  return out..sort();
}
