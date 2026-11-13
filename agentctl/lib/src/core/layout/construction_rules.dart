import '../dart_source.dart' show isGenerated, stripComments;

const constructedOnlyInData = <String>{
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

/// Package-relative lib/ path → source. `<path>:<line>: constructs <Type>`.
List<String> constructionIssues(Map<String, String> sources) {
  final issues = <String>[];
  for (final MapEntry(key: path, value: src) in sources.entries) {
    if (_exempt(path)) continue;
    final lines = stripComments(_keepBlockNewlines(src)).split('\n');
    for (final type in constructedOnlyInData) {
      final call = RegExp('(?<![\\w\$])$type\\(');
      final declared = RegExp('\\bclass\\s+$type\\b').hasMatch(src);
      for (var i = 0; i < lines.length; i++) {
        if (!call.hasMatch(lines[i])) continue;
        final t = lines[i].trim();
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

/// Block comments reduced to their newlines, so line numbers stay real.
String _keepBlockNewlines(String src) => src.replaceAllMapped(
  RegExp(r'/\*.*?\*/', dotAll: true),
  (m) => '\n' * '\n'.allMatches(m[0]!).length,
);

bool _exempt(String path) =>
    isGenerated(path) ||
    path.startsWith('lib/src/core/di/') ||
    RegExp(r'^lib/src/[^/]+/data/').hasMatch(path) ||
    path == 'lib/agentctl.dart';
