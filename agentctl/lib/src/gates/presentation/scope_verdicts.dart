import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/declarations.dart';
import 'package:agentctl/src/gates/domain/double_swap_check.dart';
import 'package:agentctl/src/gates/domain/postcondition_checks.dart';
import 'package:agentctl/src/gates/domain/refactor_cases.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/plan/domain/postcondition_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

final class _WorkspaceView implements SourceView {
  _WorkspaceView(this._ws);

  final Workspace _ws;

  @override
  bool exists(String path) => _ws.exists(path);

  @override
  String read(String path) => _ws.read(path);

  @override
  List<String> dartFiles(String dir) {
    final String abs = _ws.abs(dir);
    if (!_ws.files.exists(abs)) {
      return const <String>[];
    }
    return <String>[
      for (final FileEntry e in _ws.files.list(abs, recursive: true).orThrow())
        if (e.type == EntryType.file &&
            e.path.endsWith('.dart') &&
            !isGenerated(e.path) &&
            !e.path.contains('/.dart_tool/'))
          p.relative(e.path, from: _ws.root).replaceAll(r'\', '/'),
    ];
  }
}

List<String> postconditionVerdict(StepContext ctx) =>
    postconditionProblems(ctx.step, ctx.packageDirs, _WorkspaceView(ctx.ws));

Future<List<String>> stubDriftVerdict(StepContext ctx) async {
  final String? red = await ctx.firstRedCommit();
  final List<DeclKey> keys = stubKeys(ctx.step.stubs);
  if (red == null || keys.isEmpty) {
    return const <String>[];
  }
  final Map<DeclKey, String> was = headerIndex(
    await _libSourcesAtRed(ctx, red),
  );
  final _WorkspaceView view = _WorkspaceView(ctx.ws);
  final Map<String, String> now = <String, String>{
    for (final String dir in ctx.packageDirs)
      for (final String f in view.dartFiles(dir))
        if (f.contains('/lib/')) f: view.read(f),
  };
  return stubDriftFindings(keys, was, headerIndex(now));
}

Future<Map<String, String>> _libSourcesAtRed(
  StepContext ctx,
  String red,
) async {
  final Map<String, String> out = <String, String>{};
  for (final String dir in ctx.packageDirs) {
    final String listing = await ctx.gitRepository.out(<String>[
      'ls-tree',
      '-r',
      '--name-only',
      red,
      '--',
      dir,
    ]).orThrow();
    for (final String path in listing.split('\n')) {
      if (!path.contains('/lib/') ||
          !path.endsWith('.dart') ||
          isGenerated(path)) {
        continue;
      }
      out[path] = await ctx.gitRepository.out(<String>[
        'show',
        '$red:$path',
      ]).orThrow();
    }
  }
  return out;
}

Set<String> _pathsOf(StepContext ctx, Iterable<String> raw) => <String>{
  for (final String f in raw) ...<String>[
    f,
    ...?_resolved(resolveStepPath(f, ctx.packageDirs)),
  ],
};

Future<String> _diffOf(StepContext ctx, String base, String path) =>
    ctx.gitRepository.out(<String>[
      'diff',
      '--no-color',
      '--no-ext-diff',
      '--src-prefix=a/',
      '--dst-prefix=b/',
      '--unified=0',
      base,
      '--',
      path,
    ]).orThrow();

List<String>? _resolved(String? path) => path == null ? null : <String>[path];

Map<String, Set<String>> _earlierChainCases(StepContext ctx) {
  final Map<String, Set<String>> out = <String, Set<String>>{};
  for (final Chain chain in ctx.plan.chains) {
    if (!chain.steps.any((Step s) => s.id == ctx.step.id)) {
      continue;
    }
    for (final Step s in chain.steps) {
      if (s.id.compareTo(ctx.step.id) >= 0) {
        continue;
      }
      for (final TestSpec t in s.tests) {
        final String? path = resolveStepPath(t.file, ctx.packageDirs);
        if (path != null) {
          (out[path] ??= <String>{}).addAll(t.cases);
        }
      }
    }
  }
  return out;
}

bool _keepsChainCases(Set<String>? cases, String? after) =>
    cases != null &&
    after != null &&
    caseNames(<String, String>{'': after}).keys.toSet().containsAll(cases);

Future<List<String>> outsideTestsVerdict(
  StepContext ctx,
  List<Change> changes,
) async {
  if (ctx.step.tdd == 'refactor') {
    return const <String>[];
  }
  final String base = await ctx.base();
  final Set<String> removed = ctx.step.removesTests.toSet();
  final List<Change> testChanges = <Change>[
    for (final Change c in changes)
      if (c.path.endsWith('_test.dart') &&
          ctx.inStepPackages(c.path) &&
          !c.path.contains('/test/support/'))
        c,
  ];
  final Map<String, String> before = <String, String>{};
  final Map<String, String> after = <String, String>{};
  for (final Change c in testChanges) {
    if (c.status != 'A') {
      before[c.path] = await ctx.gitRepository.out(<String>[
        'show',
        '$base:${c.path}',
      ]).orThrow();
    }
    if (ctx.ws.exists(c.path)) {
      after[c.path] = ctx.ws.read(c.path);
    }
  }
  final Set<String> allowed = _pathsOf(ctx, <String>[
    for (final TestSpec t in ctx.step.tests) t.file,
    ...ctx.step.goldens,
    ...ctx.step.removesFiles,
    ...ctx.step.deletes.where((String d) => d.contains('/')),
  ]);
  final Map<String, Set<String>> chainCases = _earlierChainCases(ctx);
  for (final Change c in testChanges) {
    if (_keepsChainCases(chainCases[c.path], after[c.path])) {
      allowed.add(c.path);
      continue;
    }
    if (onlyRemovesCases(before[c.path], after[c.path], removed) ||
        onlySwapsDoubles(await _diffOf(ctx, base, c.path), before[c.path])) {
      allowed.add(c.path);
    }
  }
  final Map<String, String> resolvedMoves = <String, String>{};
  for (final MapEntry<String, String> m in ctx.step.moves.entries) {
    final String? from = resolveStepPath(m.key, ctx.packageDirs);
    final String? to = resolveStepPath(m.value, ctx.packageDirs);
    if (from != null && to != null) {
      resolvedMoves[from] = to;
    }
  }
  return <String>[
    ...outsideTestFiles(
      changes: changes,
      packageDirs: ctx.packageDirs,
      allowed: allowed,
      moved: _pathsOf(ctx, <String>[
        ...ctx.step.moves.keys,
        ...ctx.step.moves.values,
      ]),
    ),
    ...movedCaseProblems(
      before: before,
      after: after,
      moves: resolvedMoves,
      removed: removed,
    ),
  ];
}
