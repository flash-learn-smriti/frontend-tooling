import 'package:agentctl/src/core/dart_source.dart'
    show isGenerated, stripComments;

final _patterns = <RegExp>[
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

/// Package-relative lib/ path → source. `<path>:<line>: direct io (<token>)`.
List<String> directIoIssues(Map<String, String> sources) {
  final issues = <String>[];
  for (final MapEntry(key: path, value: src) in sources.entries) {
    if (_exempt(path)) continue;
    final lines = stripComments(_keepBlockNewlines(src)).split('\n');
    for (var i = 0; i < lines.length; i++) {
      for (final pattern in _patterns) {
        final match = pattern.firstMatch(lines[i]);
        if (match == null) continue;
        issues.add('$path:${i + 1}: direct io (${match[0]})');
        break;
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
    path.startsWith('lib/src/workspace/data/') ||
    path == 'lib/src/core/layout/direct_io_rules.dart';
