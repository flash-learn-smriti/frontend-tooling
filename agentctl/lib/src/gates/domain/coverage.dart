import 'package:agentctl/src/gates/domain/flutter_tests.dart';

import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/workspace.dart';
import 'entities/line_coverage.dart';

/// The line coverage of the package at [packageDir]'s own test run.
Future<GateResult> measureCoverage(Workspace ws, String packageDir) async {
  final lcovPath = '$packageDir/coverage/lcov.info';
  if (ws.exists(lcovPath)) ws.files.delete(ws.abs(lcovPath)).orThrow();
  final run = await runPackageTests(ws, packageDir, coverage: true);
  if (!run.compiled) {
    return GateResult(
      'coverage',
      ok: false,
      summary: '$packageDir: tests do not compile',
    );
  }
  if (!run.allPassed) {
    return GateResult(
      'coverage',
      ok: false,
      summary: '$packageDir: ${run.failing.length} failing tests',
    );
  }
  if (!ws.exists(lcovPath)) {
    return GateResult(
      'coverage',
      ok: false,
      summary: '$packageDir: no coverage/lcov.info written',
    );
  }
  final c = lineCoverageOf(ws.read(lcovPath), packageDir);
  return GateResult(
    'coverage',
    ok: true,
    summary:
        '$packageDir line coverage ${c.percent}% '
        '(${c.hit}/${c.executable} lines)',
    data: {'percent': c.percent, 'hit': c.hit, 'executable': c.executable},
  );
}
