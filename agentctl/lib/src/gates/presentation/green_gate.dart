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
import 'package:path/path.dart' as p;

Future<GateResult> green(
  StepContext ctx, {
  required ConfigFiles configFiles,
  String? configPath,
  bool selfHosting = false,
}) async {
  final Step step = ctx.step;
  await fixAndFormat(ctx, tests: false);
  final List<String> problems = <String>[];
  final Map<String, Object?> details = <String, Object?>{};

  final List<String> testEdits;
  if (step.tdd == 'refactor') {
    testEdits = const <String>[];
  } else if (step.tdd == 'none') {
    testEdits = <String>[
      for (final Change c in await ctx.gitRepository.uncommitted().orThrow())
        if (c.isTest && c.status != 'D') c.toString(),
    ];
  } else {
    final String? redSha = await ctx.redCommit();
    if (redSha == null) {
      return GateResult(
        'green',
        ok: false,
        summary: 'no red commit for ${step.id} — run red first',
      );
    }
    final String frozen = await ctx.testsFrozenAt() ?? redSha;
    testEdits = <String>[
      for (final Change c
          in await ctx.gitRepository.changesSince(frozen).orThrow())
        if (c.isTest &&
            ctx.packageDirs.any((String d) => c.path.startsWith('$d/')))
          c.toString(),
    ];
  }
  if (testEdits.isNotEmpty) {
    problems.add('test files changed after red: ${testEdits.join(', ')}');
  }
  final List<String> stubs = <String>[];
  for (final String dir in ctx.packageDirs) {
    final String lib = ctx.ws.abs('$dir/lib');
    if (!ctx.ws.files.exists(lib)) {
      continue;
    }
    for (final FileEntry f
        in ctx.ws.files.list(lib, recursive: true).orThrow()) {
      if (f.type != EntryType.file || !f.path.endsWith('.dart')) {
        continue;
      }
      if (stubCount(ctx.ws.files.read(f.path).orThrow()) > 0) {
        stubs.add(p.relative(f.path, from: ctx.ws.root).replaceAll(r'\', '/'));
      }
    }
  }
  if (stubs.isNotEmpty) {
    problems.add('stubs left in ${stubs.join(', ')}');
  }

  final List<String> failing = <String>[];
  final List<String> failingErrors = <String>[];
  bool casesTestSide = true;
  bool loadsTestSide = true;
  final List<String> verifyFailed = <String>[];
  try {
    for (final MapEntry<String, List<String>>(
          key: String dir,
          value: List<String> files,
        )
        in ctx.testsByPackage().entries) {
      final TestRun run = await runFlutterTests(ctx.ws, dir, files);
      if (!run.compiled) {
        problems.add('$dir: tests do not compile');
        details['$dir.load_errors'] = run.loadErrors;
        failingErrors.addAll(run.loadErrors);
        if (!run.loadErrors.every(isTestSideLoadError)) {
          loadsTestSide = false;
        }
      }
      for (final TestOutcome t in run.failing) {
        failing.add('${packageRelative(t.file, dir)}: ${t.name}');
        failingErrors.addAll(t.errors);
        if (!isTestSideCase(t)) {
          casesTestSide = false;
        }
      }
      if (!run.allPassed) {
        details['$dir.output'] = run.rawTail;
      }
    }
    if (failing.isNotEmpty) {
      problems.add('${failing.length} planned test(s) fail');
    }

    for (final String command in step.verify) {
      final ProcResult r = await runVerifyCommand(ctx.ws, command);
      if (!r.ok) {
        verifyFailed.add(command);
        details['verify: $command'] = tail(r.output);
      }
    }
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
  if (verifyFailed.isNotEmpty) {
    problems.add('verify failed: ${verifyFailed.join(' ; ')}');
  }

  final StaticVerdicts? statics = problems.isEmpty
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
      problems.add('postconditions: ${postconditions.join('; ')}');
    }
  }
  problems.addAll(statics?.problems ?? const <String>[]);

  // ponytail: A run with problems in more than one package is never routed as
  // test-side, even when each package's own failures are test-side.
  final bool testSideOnly =
      (failing.isNotEmpty || failingErrors.isNotEmpty) &&
      problems.length == 1 &&
      casesTestSide &&
      loadsTestSide;

  return GateResult(
    'green',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? 'green: planned tests and verify pass'
        : problems.join('; '),
    data: <String, Object?>{
      'failing_tests': failing.take(20).toList(),
      'test_edits': testEdits,
      'stubs_left': stubs,
      'verify_failed': verifyFailed,
      ...?statics?.data,
      'failing_errors': testSideOnly
          ? failingErrors.toSet().take(20).toList()
          : <String>[],
    },
    details: details,
  );
}
