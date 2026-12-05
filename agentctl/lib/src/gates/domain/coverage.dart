import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/entities/line_coverage.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

Future<GateResult> measureCoverage(Workspace ws, String packageDir) async {
  final String lcovPath = '$packageDir/coverage/lcov.info';
  if (ws.exists(lcovPath)) {
    ws.files.delete(ws.abs(lcovPath)).orThrow();
  }
  final TestRun run = await runPackageTests(ws, packageDir, coverage: true);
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
  final LineCoverage c = lineCoverageOf(ws.read(lcovPath), packageDir);
  return GateResult(
    'coverage',
    ok: true,
    summary:
        '$packageDir line coverage ${c.percent}% '
        '(${c.hit}/${c.executable} lines)',
    data: <String, Object?>{
      'percent': c.percent,
      'hit': c.hit,
      'executable': c.executable,
    },
  );
}
