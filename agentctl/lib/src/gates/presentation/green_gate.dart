import 'package:path/path.dart' as p;

import '../../core/dart_source.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/virtual_display.dart';
import '../domain/device_tests.dart';
import '../domain/flutter_tests.dart';
import '../domain/step_context.dart';
import 'agent_tools.dart';

/// Green: the pinned tests pass untouched, no stub is left, and the step's own
/// verify commands succeed.
Future<GateResult> green(StepContext ctx) async {
  final step = ctx.step;
  final problems = <String>[];
  final details = <String, Object?>{};

  // Tests are frozen once red is committed; a tdd:none step may only delete;
  // a tdd:refactor step may edit them (its check judges the case names).
  final List<String> testEdits;
  if (step.tdd == 'refactor') {
    testEdits = const [];
  } else if (step.tdd == 'none') {
    testEdits = [
      for (final c in await ctx.gitRepository.uncommitted().orThrow())
        if (c.isTest && c.status != 'D') c.toString(),
    ];
  } else {
    final redSha = await ctx.redCommit();
    if (redSha == null) {
      return GateResult(
        'green',
        ok: false,
        summary: 'no red commit for ${step.id} — run red first',
      );
    }
    // Red froze its packages' tests only: one a dev merge changed elsewhere
    // since is no edit of this step's.
    final frozen = await ctx.testsFrozenAt() ?? redSha;
    testEdits = [
      for (final c in await ctx.gitRepository.changesSince(frozen).orThrow())
        if (c.isTest && ctx.packageDirs.any((d) => c.path.startsWith('$d/')))
          c.toString(),
    ];
  }
  if (testEdits.isNotEmpty) {
    problems.add('test files changed after red: ${testEdits.join(', ')}');
  }

  final stubs = <String>[];
  for (final dir in ctx.packageDirs) {
    final lib = ctx.ws.abs('$dir/lib');
    if (!ctx.ws.files.exists(lib)) continue;
    for (final f in ctx.ws.files.list(lib, recursive: true).orThrow()) {
      if (f.type != EntryType.file || !f.path.endsWith('.dart')) continue;
      if (stubCount(ctx.ws.files.read(f.path).orThrow()) > 0) {
        stubs.add(p.relative(f.path, from: ctx.ws.root).replaceAll(r'\', '/'));
      }
    }
  }
  if (stubs.isNotEmpty) problems.add('stubs left in ${stubs.join(', ')}');

  final failing = <String>[];
  final verifyFailed = <String>[];
  try {
    for (final MapEntry(key: dir, value: files)
        in ctx.testsByPackage().entries) {
      final run = await runFlutterTests(ctx.ws, dir, files);
      if (!run.compiled) {
        problems.add('$dir: tests do not compile');
        details['$dir.load_errors'] = run.loadErrors;
      }
      for (final t in run.failing) {
        failing.add('${packageRelative(t.file, dir)}: ${t.name}');
      }
      if (!run.allPassed) details['$dir.output'] = run.rawTail;
    }
    if (failing.isNotEmpty) {
      problems.add('${failing.length} planned test(s) fail');
    }

    for (final command in step.verify) {
      final r = await runVerifyCommand(ctx.ws, command);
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
      data: {
        'display_unavailable': [e.reason],
      },
    );
  }
  if (verifyFailed.isNotEmpty) {
    problems.add('verify failed: ${verifyFailed.join(' ; ')}');
  }

  return GateResult(
    'green',
    ok: problems.isEmpty,
    summary: problems.isEmpty
        ? 'green: planned tests and verify pass'
        : problems.join('; '),
    data: {
      'failing_tests': failing.take(20).toList(),
      'test_edits': testEdits,
      'stubs_left': stubs,
      'verify_failed': verifyFailed,
    },
    details: details,
  );
}
