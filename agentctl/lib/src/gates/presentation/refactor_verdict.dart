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

Future<({Map<String, String> before, Map<String, String> tests})>
_testSourcesOf(StepContext ctx, String base, String dir) async {
  final Map<String, String> before = <String, String>{};
  final Map<String, String> tests = <String, String>{};
  for (final String sub in testDirs) {
    before.addAll(await _sourcesAt(ctx.gitRepository, base, dir, sub));
    tests.addAll(_sourcesNow(ctx.ws, dir, sub));
  }
  return (before: before, tests: tests);
}

Set<String> _changedLib(String dir, List<Change> changes) => <String>{
  for (final Change c in changes)
    if (c.path.startsWith('$dir/lib/') && c.path.endsWith('.dart'))
      p.posix.relative(c.path, from: dir),
};

Set<String> _changedTests(String dir, List<Change> changes) => <String>{
  for (final Change c in changes)
    if (c.path.startsWith('$dir/test/')) p.posix.relative(c.path, from: dir),
};

List<String> _testsToRun(
  StepContext ctx,
  String dir,
  Map<String, String> tests,
  List<Change> changes,
) => testsToRun(
  testSources: tests,
  libSources: _sourcesNow(ctx.ws, dir, 'lib'),
  changedLib: _changedLib(dir, changes),
  changedTests: _changedTests(dir, changes),
  packageName: _packageName(ctx.ws, dir),
).where((String f) => !isIntegrationTest(f)).toList();

Future<RefactorVerdict> refactorVerdict(
  StepContext ctx,
  String base,
  List<Change> changes,
) async {
  final List<String> lost = <String>[];
  final List<String> weakened = <String>[];
  final List<String> failing = <String>[];
  for (final String dir in ctx.packageDirs) {
    final ({Map<String, String> before, Map<String, String> tests}) src =
        await _testSourcesOf(ctx, base, dir);
    lost.addAll(lostCases(caseNames(src.before), caseNames(src.tests)));
    final int was = assertionTotal(src.before);
    final int now = assertionTotal(src.tests);
    if (now < was) {
      weakened.add('$dir: $was assertions before, $now now');
    }
    final List<String> files = _testsToRun(ctx, dir, src.tests, changes);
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
