import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

List<String> dirsOf(Workspace ws, Step s) => [
  for (final n in s.packages)
    ws.packageDir(n) ?? (throw GateError('${s.path}: unknown package $n')),
];

bool Function(String) inStep(Workspace ws, Step s) {
  final dirs = dirsOf(ws, s);
  return (path) =>
      path == 'pubspec.lock' || dirs.any((d) => path.startsWith('$d/'));
}

String scopeOf(Step s) {
  final m = RegExp(r'^\w+\(([^)]+)\)').firstMatch(s.commit);
  return m == null ? '' : '(${m[1]})';
}

String lowerFirst(String s) =>
    s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

String commitType(Step s) {
  final m = RegExp(r'^(\w+)').firstMatch(s.commit);
  return m?[1] ?? 'feat';
}
