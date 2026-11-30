import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../../core/dart_source.dart';
import '../../core/failure_bridge.dart';
import '../../workspace/domain/entities/git_entities.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/test_paths.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/flutter_tests.dart';
import '../domain/refactor_cases.dart';
import '../domain/step_context.dart';

/// What a `tdd: refactor` step did to its packages' tests.
class RefactorVerdict {
  const RefactorVerdict({
    this.lost = const [],
    this.weakened = const [],
    this.failing = const [],
  });

  /// Case names the step's packages had at the base and no longer have.
  final List<String> lost;

  /// Packages whose assertion total dropped.
  final List<String> weakened;

  /// Selected cases that fail, or suites that do not load.
  final List<String> failing;
}

/// Every non-generated `.dart` file of [dir]/[sub] at [rev], keyed by its
/// package-relative path.
Future<Map<String, String>> _sourcesAt(
  GitRepositoryInterface git,
  String rev,
  String dir,
  String sub,
) async {
  final names = await git.out([
    'ls-tree',
    '-r',
    '--name-only',
    rev,
    '--',
    '$dir/$sub',
  ]).orThrow();
  return {
    for (final path in names.split('\n'))
      if (path.endsWith('.dart') && !isGenerated(path))
        p.posix.relative(path, from: dir): await git.out([
          'show',
          '$rev:$path',
        ]).orThrow(),
  };
}

/// The same files of the working tree.
Map<String, String> _sourcesNow(Workspace ws, String dir, String sub) {
  final root = ws.abs('$dir/$sub');
  if (!ws.files.exists(root)) return const {};
  return {
    for (final f in ws.files.list(root, recursive: true).orThrow())
      if (f.type == EntryType.file &&
          f.path.endsWith('.dart') &&
          !isGenerated(f.path))
        p.relative(f.path, from: ws.abs(dir)).replaceAll(r'\', '/'): ws.files
            .read(f.path)
            .orThrow(),
  };
}

String _packageName(Workspace ws, String dir) {
  final pubspec = '$dir/pubspec.yaml';
  if (ws.exists(pubspec)) {
    final yaml = loadYaml(ws.read(pubspec));
    if (yaml is YamlMap && yaml['name'] is String) {
      return yaml['name'] as String;
    }
  }
  return p.basename(dir);
}

/// Judges a `tdd: refactor` step against its [base]: a case name that is gone,
/// a lower assertion total, and the test files the step could have broken.
Future<RefactorVerdict> refactorVerdict(
  StepContext ctx,
  String base,
  List<Change> changes,
) async {
  final lost = <String>[];
  final weakened = <String>[];
  final failing = <String>[];
  for (final dir in ctx.packageDirs) {
    final before = <String, String>{};
    final tests = <String, String>{};
    for (final sub in testDirs) {
      before.addAll(await _sourcesAt(ctx.gitRepository, base, dir, sub));
      tests.addAll(_sourcesNow(ctx.ws, dir, sub));
    }
    lost.addAll(lostCases(caseNames(before), caseNames(tests)));
    final was = assertionTotal(before);
    final now = assertionTotal(tests);
    if (now < was) weakened.add('$dir: $was assertions before, $now now');

    String rel(String path) => p.posix.relative(path, from: dir);
    final changedLib = {
      for (final c in changes)
        if (c.path.startsWith('$dir/lib/') && c.path.endsWith('.dart'))
          rel(c.path),
    };
    final changedTests = {
      for (final c in changes)
        if (c.path.startsWith('$dir/test/')) rel(c.path),
    };
    final files = testsToRun(
      testSources: tests,
      libSources: _sourcesNow(ctx.ws, dir, 'lib'),
      changedLib: changedLib,
      changedTests: changedTests,
      packageName: _packageName(ctx.ws, dir),
    ).where((f) => !isIntegrationTest(f)).toList();
    if (files.isEmpty) continue;
    final run = await runFlutterTests(ctx.ws, dir, files);
    failing.addAll(run.loadErrors);
    failing.addAll([for (final t in run.failing) '${t.file}: ${t.name}']);
  }
  return RefactorVerdict(lost: lost, weakened: weakened, failing: failing);
}
