import 'package:agentctl/src/core/dart_source.dart' show isGenerated;
import 'package:agentctl/src/core/layout/uncommented_lines.dart';

const Set<String> constructedOnlyInData = <String>{
  'Repo',
  'Git',
  'GhCli',
  'GhBoard',
  'ClaudeCli',
  'IoShell',
  'GitRepository',
  'GitHubRepository',
  'BoardRepository',
  'RunShLauncher',
  'IoFileStore',
  'SystemClock',
  'IoProcessControl',
  'IoLockStore',
  'IoConfigFiles',
  'IoHostEnvironment',
};

List<String> constructionIssues(Map<String, String> sources) {
  final List<String> issues = <String>[];
  for (final MapEntry<String, String>(key: String path, value: String src)
      in sources.entries) {
    if (_exempt(path)) {
      continue;
    }
    final List<String> lines = uncommentedLines(src);
    for (final String type in constructedOnlyInData) {
      issues.addAll(_constructionsOf(path, src, lines, type));
    }
  }
  return issues;
}

List<String> _constructionsOf(
  String path,
  String src,
  List<String> lines,
  String type,
) {
  final RegExp call = RegExp('(?<![\\w\$])$type\\(');
  final bool declared = RegExp('\\bclass\\s+$type\\b').hasMatch(src);
  return <String>[
    for (int i = 0; i < lines.length; i++)
      if (call.hasMatch(lines[i]) &&
          !_isDeclaration(lines[i].trim(), type, declared))
        '$path:${i + 1}: constructs $type',
  ];
}

bool _isDeclaration(String trimmed, String type, bool declared) =>
    declared &&
    (trimmed.startsWith('$type(') || trimmed.startsWith('const $type('));

bool _exempt(String path) =>
    isGenerated(path) ||
    path.startsWith('lib/src/core/di/') ||
    RegExp('^lib/src/[^/]+/data/').hasMatch(path) ||
    path == 'lib/agentctl.dart';
