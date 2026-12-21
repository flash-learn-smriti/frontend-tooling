import 'package:agentctl/src/core/dart_source.dart'
    show isGenerated, stripComments;

final List<RegExp> _patterns = <RegExp>[
  RegExp(r'\b(File|Directory|Link)\('),
  RegExp(r'\b(File|Directory)\.'),
  RegExp(r'\bFileSystemEntity\b'),
  RegExp(r'\bRandomAccessFile\b'),
  RegExp(r'\bIOSink\b'),
  RegExp(r'\bFileMode\b'),
  RegExp(r'\bFileLock\b'),
  RegExp(r'\bDateTime\.now\('),
  RegExp(r'\bPlatform\.environment\b'),
];

List<String> directIoIssues(Map<String, String> sources) {
  final List<String> issues = <String>[];
  for (final MapEntry<String, String>(key: String path, value: String src)
      in sources.entries) {
    if (_exempt(path)) {
      continue;
    }
    final List<String> lines = stripComments(_keepBlockNewlines(src))
        .split('\n');
    for (int i = 0; i < lines.length; i++) {
      for (final RegExp pattern in _patterns) {
        final RegExpMatch? match = pattern.firstMatch(lines[i]);
        if (match == null) {
          continue;
        }
        issues.add('$path:${i + 1}: direct io (${match[0]})');
        break;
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
    path.startsWith('lib/src/workspace/data/') ||
    path == 'lib/src/core/layout/direct_io_rules.dart';
