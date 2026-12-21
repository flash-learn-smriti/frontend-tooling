import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart';

typedef FallbackGap = ({String file, int line, String type, String hint});

Future<List<FallbackGap>> stepFallbackGaps(StepContext ctx) async {
  final List<FallbackGap> gaps = <FallbackGap>[];
  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> files,
      )
      in ctx.testsByPackage().entries) {
    if (!HostLayout.codeRoots.any(dir.startsWith)) {
      continue;
    }
    final FallbackCoverage coverage = await checkFallbackCoverage(
      packageRoot: ctx.ws.abs(dir),
      testFiles: <String>[
        for (final String f in files) ctx.ws.abs(p.posix.join(dir, f)),
      ],
    );
    for (final FallbackViolation v in coverage.violations) {
      gaps.add((
        file: p.relative(v.file, from: ctx.ws.root),
        line: v.line,
        type: v.type,
        hint: 'add ${v.registration} to $dir/$fallbackConfigPath',
      ));
    }
  }
  return gaps;
}
