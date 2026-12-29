import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/analyzer_cache.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/dead_code_graph.dart';
import 'package:ws_runner/src/quality/dead_code_references.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

Future<void> checkDeadCode(
  QualityContext context, {
  required String root,
  required Map<String, bool> inputs,
  HostFiles files = const IoHostFiles(),
}) async {
  if (context.targets.isEmpty) {
    return;
  }
  final Map<String, String> absolutePaths = <String, String>{
    for (final String path in inputs.keys)
      path: analyzerPath(p.join(root, path)),
  };
  final AnalysisContextCollection collection = AnalysisContextCollection(
    includedPaths: absolutePaths.values.toList(),
    sdkPath: dartSdkPath(files: files),
  );
  final DeadCodeGraph graph = DeadCodeGraph();
  try {
    for (final MapEntry<String, String> entry in absolutePaths.entries) {
      final String path = entry.key;
      final ResolvedUnitResult result = await _resolvedUnit(
        collection,
        entry.value,
        path,
      );
      _rejectErrors(result, path);
      graph
        ..addUnit(result.unit, path, caller: inputs[path]!)
        ..addBranches(result, path, files: files);
    }
    graph.report(context);
  } finally {
    await collection.dispose();
  }
}

Future<ResolvedUnitResult> _resolvedUnit(
  AnalysisContextCollection collection,
  String absolute,
  String path,
) async {
  final SomeResolvedUnitResult result = await collection
      .contextFor(absolute)
      .currentSession
      .getResolvedUnit(absolute);
  if (result is! ResolvedUnitResult || !result.exists) {
    throw FormatException('$deadCodeRule: could not resolve $path');
  }
  return result;
}

void _rejectErrors(ResolvedUnitResult result, String path) {
  for (final Diagnostic diagnostic in result.diagnostics) {
    if (diagnostic.severity == Severity.error) {
      final int line = result.lineInfo
          .getLocation(diagnostic.offset)
          .lineNumber;
      throw FormatException(
        '$deadCodeRule: $path:$line: ${diagnostic.message}',
      );
    }
  }
}
