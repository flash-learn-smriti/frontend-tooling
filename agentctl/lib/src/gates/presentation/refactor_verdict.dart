import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/refactor_cases.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

class RefactorVerdict {
  const RefactorVerdict({
    this.lost = const <String>[],
    this.weakened = const <String>[],
    this.failing = const <String>[],
  });

  final List<String> lost;

  final List<String> weakened;

  final List<String> failing;
}

Future<Map<String, String>> _sourcesAt(
  GitRepositoryInterface git,
  String rev,
  String dir,
  String sub,
) async {
  final String names = await git.out(<String>[
    'ls-tree',
    '-r',
    '--name-only',
    rev,
    '--',
    '$dir/$sub',
  ]).orThrow();
  return <String, String>{
    for (final String path in names.split('\n'))
      if (path.endsWith('.dart') && !isGenerated(path))
        p.posix.relative(path, from: dir): await git.out(<String>[
          'show',
          '$rev:$path',
        ]).orThrow(),
  };
}

Map<String, String> _sourcesNow(Workspace ws, String dir, String sub) {
  final String root = ws.abs('$dir/$sub');
  if (!ws.files.exists(root)) {
    return const <String, String>{};
  }
  return <String, String>{
    for (final FileEntry f in ws.files.list(root, recursive: true).orThrow())
      if (f.type == EntryType.file &&
          f.path.endsWith('.dart') &&
          !isGenerated(f.path))
        p.relative(f.path, from: ws.abs(dir)).replaceAll(r'\', '/'): ws.files
            .read(f.path)
            .orThrow(),
  };
}

String _packageName(Workspace ws, String dir) {
  final String pubspec = '$dir/pubspec.yaml';
  if (ws.exists(pubspec)) {
    final Object? yaml = loadYaml(ws.read(pubspec));
    if (yaml is YamlMap && yaml['name'] is String) {
      return yaml['name'] as String;
    }
  }
  return p.basename(dir);
}

Future<RefactorVerdict> refactorVerdict(
  StepContext ctx,
  String base,
  List<Change> changes,
) async {
  final List<String> lost = <String>[];
  final List<String> weakened = <String>[];
  final List<String> failing = <String>[];
  for (final String dir in ctx.packageDirs) {
    final Map<String, String> before = <String, String>{};
    final Map<String, String> tests = <String, String>{};
    for (final String sub in testDirs) {
      before.addAll(await _sourcesAt(ctx.gitRepository, base, dir, sub));
      tests.addAll(_sourcesNow(ctx.ws, dir, sub));
    }
    lost.addAll(lostCases(caseNames(before), caseNames(tests)));
    final int was = assertionTotal(before);
    final int now = assertionTotal(tests);
    if (now < was) {
      weakened.add('$dir: $was assertions before, $now now');
    }

    String rel(String path) => p.posix.relative(path, from: dir);
    final Set<String> changedLib = <String>{
      for (final Change c in changes)
        if (c.path.startsWith('$dir/lib/') && c.path.endsWith('.dart'))
          rel(c.path),
    };
    final Set<String> changedTests = <String>{
      for (final Change c in changes)
        if (c.path.startsWith('$dir/test/')) rel(c.path),
    };
    final List<String> files = testsToRun(
      testSources: tests,
      libSources: _sourcesNow(ctx.ws, dir, 'lib'),
      changedLib: changedLib,
      changedTests: changedTests,
      packageName: _packageName(ctx.ws, dir),
    ).where((String f) => !isIntegrationTest(f)).toList();
    if (files.isEmpty) {
      continue;
    }
    final TestRun run = await runFlutterTests(ctx.ws, dir, files);
    failing
      ..addAll(run.loadErrors)
      ..addAll(<String>[
        for (final TestOutcome t in run.failing) '${t.file}: ${t.name}',
      ]);
  }
  return RefactorVerdict(lost: lost, weakened: weakened, failing: failing);
}
