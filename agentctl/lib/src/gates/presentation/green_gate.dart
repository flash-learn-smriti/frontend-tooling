import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/device_tests.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/agent_tools.dart';
import 'package:agentctl/src/gates/presentation/autofix.dart';
import 'package:agentctl/src/gates/presentation/scope_verdicts.dart';
import 'package:agentctl/src/gates/presentation/static_verdicts.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

Future<GateResult> green(
  StepContext ctx, {
  required ConfigFiles configFiles,
  String? configPath,
  bool selfHosting = false,
}) async {
  final Step step = ctx.step;
  await fixAndFormat(ctx, tests: false);
  final List<String>? testEdits = await _testEdits(ctx);
  if (testEdits == null) {
    return _noRedCommit(step);
  }
  final _GreenState state = _GreenState(testEdits, _stubFiles(ctx));
  if (testEdits.isNotEmpty) {
    state.problems.add('test files changed after red: ${testEdits.join(', ')}');
  }
  if (state.stubs.isNotEmpty) {
    state.problems.add('stubs left in ${state.stubs.join(', ')}');
  }

  try {
    await _runTests(ctx, state);
    await _runVerify(ctx, step.verify, state);
  } on DisplayUnavailable catch (e) {
    return GateResult(
      'green',
      ok: false,
      summary: 'display unavailable: ${e.reason}',
      data: <String, Object?>{
        'display_unavailable': <String>[e.reason],
      },
    );
  }
  if (state.verifyFailed.isNotEmpty) {
    state.problems.add('verify failed: ${state.verifyFailed.join(' ; ')}');
  }

  final StaticVerdicts? statics = state.problems.isEmpty
      ? await staticVerdicts(
          ctx,
          configFiles: configFiles,
          configPath: configPath,
          selfHosting: selfHosting,
        )
      : null;
  if (statics == null) {
    final List<String> postconditions = postconditionVerdict(ctx);
    if (postconditions.isNotEmpty) {
      state.problems.add('postconditions: ${postconditions.join('; ')}');
    }
  }
  state.problems.addAll(statics?.problems ?? const <String>[]);

  return _verdict(state, statics);
}

GateResult _noRedCommit(Step step) => GateResult(
  'green',
  ok: false,
  summary: 'no red commit for ${step.id} — run red first',
);

Future<List<String>?> _testEdits(StepContext ctx) async {
  final String tdd = ctx.step.tdd;
  if (tdd == 'refactor') {
    return const <String>[];
  }
  if (tdd == 'none') {
    return _uncommittedTestEdits(ctx);
  }
  return _testEditsSinceRed(ctx);
}

Future<List<String>> _uncommittedTestEdits(StepContext ctx) async => <String>[
  for (final Change c in await ctx.gitRepository.uncommitted().orThrow())
    if (c.isTest &&
        c.status != 'D' &&
        ctx.packageDirs.any((String d) => c.path.startsWith('$d/')))
      c.toString(),
];

Future<List<String>?> _testEditsSinceRed(StepContext ctx) async {
  final String? redSha = await ctx.redCommit();
  if (redSha == null) {
    return null;
  }
  final String frozen = await ctx.testsFrozenAt() ?? redSha;
  return <String>[
    for (final Change c
        in await ctx.gitRepository.changesSince(frozen).orThrow())
      if (c.isTest &&
          ctx.packageDirs.any((String d) => c.path.startsWith('$d/')))
        c.toString(),
  ];
}

List<String> _stubFiles(StepContext ctx) => <String>[
  for (final String dir in ctx.packageDirs)
    ..._stubsUnder(ctx.ws, ctx.ws.abs('$dir/lib')),
];

List<String> _stubsUnder(Workspace ws, String lib) {
  if (!ws.files.exists(lib)) {
    return const <String>[];
  }
  return <String>[
    for (final FileEntry f in ws.files.list(lib, recursive: true).orThrow())
      if (_isDartFile(f) && stubCount(ws.files.read(f.path).orThrow()) > 0)
        p.relative(f.path, from: ws.root).replaceAll(r'\', '/'),
  ];
}

bool _isDartFile(FileEntry f) =>
    f.type == EntryType.file && f.path.endsWith('.dart');

Future<void> _runTests(StepContext ctx, _GreenState state) async {
  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> files,
      )
      in ctx.testsByPackage().entries) {
    final TestRun run = await runFlutterTests(ctx.ws, dir, files);
    state.recordRun(dir, run);
  }
  if (state.failing.isNotEmpty) {
    state.problems.add('${state.failing.length} planned test(s) fail');
  }
}

Future<void> _runVerify(
  StepContext ctx,
  List<String> commands,
  _GreenState state,
) async {
  for (final String command in commands) {
    final ProcResult r = await runVerifyCommand(ctx.ws, command);
    if (!r.ok) {
      state.verifyFailed.add(command);
      state.details['verify: $command'] = tail(r.output);
    }
  }
}

GateResult _verdict(_GreenState s, StaticVerdicts? statics) {
  return GateResult(
    'green',
    ok: s.problems.isEmpty,
    summary: s.problems.isEmpty
        ? 'green: planned tests and verify pass'
        : s.problems.join('; '),
    data: <String, Object?>{
      'failing_tests': s.failing.take(20).toList(),
      'test_edits': s.testEdits,
      'stubs_left': s.stubs,
      'verify_failed': s.verifyFailed,
      ...?statics?.data,
      'failing_errors': s.testSideOnly
          ? s.failingErrors.toSet().take(20).toList()
          : <String>[],
    },
    details: s.details,
  );
}

class _GreenState {
  _GreenState(this.testEdits, this.stubs);

  final List<String> testEdits;
  final List<String> stubs;
  final List<String> problems = <String>[];
  final Map<String, Object?> details = <String, Object?>{};
  final List<String> failing = <String>[];
  final List<String> failingErrors = <String>[];
  final List<String> verifyFailed = <String>[];
  bool casesTestSide = true;
  bool loadsTestSide = true;

  // ponytail: A run with problems in more than one package is never routed as
  // test-side, even when each package's own failures are test-side.
  bool get testSideOnly =>
      (failing.isNotEmpty || failingErrors.isNotEmpty) &&
      problems.length == 1 &&
      casesTestSide &&
      loadsTestSide;

  void recordRun(String dir, TestRun run) {
    if (!run.compiled) {
      _recordLoadErrors(dir, run);
    }
    for (final TestOutcome t in run.failing) {
      _recordFailure(dir, t);
    }
    if (!run.allPassed) {
      details['$dir.output'] = run.rawTail;
    }
  }

  void _recordLoadErrors(String dir, TestRun run) {
    problems.add('$dir: tests do not compile');
    details['$dir.load_errors'] = run.loadErrors;
    failingErrors.addAll(run.loadErrors);
    if (!run.loadErrors.every(isTestSideLoadError)) {
      loadsTestSide = false;
    }
  }

  void _recordFailure(String dir, TestOutcome t) {
    failing.add('${packageRelative(t.file, dir)}: ${t.name}');
    failingErrors.addAll(t.errors);
    if (!isTestSideCase(t)) {
      casesTestSide = false;
    }
  }
}
