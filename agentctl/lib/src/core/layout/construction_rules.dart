import 'package:agentctl/src/core/dart_source.dart'
    show isGenerated, stripComments;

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
    final List<String> lines = stripComments(_keepBlockNewlines(src))
        .split('\n');
    for (final String type in constructedOnlyInData) {
      final RegExp call = RegExp('(?<![\\w\$])$type\\(');
      final bool declared = RegExp('\\bclass\\s+$type\\b').hasMatch(src);
      for (int i = 0; i < lines.length; i++) {
        if (!call.hasMatch(lines[i])) {
          continue;
        }
        final String t = lines[i].trim();
        if (declared &&
            (t.startsWith('$type(') || t.startsWith('const $type('))) {
          continue;
        }
        issues.add('$path:${i + 1}: constructs $type');
      }
    }
  }
  return issues;
}

String _keepBlockNewlines(String src) => src.replaceAllMapped(
  RegExp(r'/\*.*?\*/', dotAll: true),
  (Match m) => '\n' * '\n'.allMatches(m[0]!).length,
);

bool _exempt(String path) =>
    isGenerated(path) ||
    path.startsWith('lib/src/core/di/') ||
    RegExp('^lib/src/[^/]+/data/').hasMatch(path) ||
    path == 'lib/agentctl.dart';
