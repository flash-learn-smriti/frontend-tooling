import 'package:agentctl/src/core/dart_source.dart' show isGenerated;
import 'package:agentctl/src/core/layout/uncommented_lines.dart';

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
    final List<String> lines = uncommentedLines(src);
    for (int i = 0; i < lines.length; i++) {
      final String? hit = _firstHit(lines[i]);
      if (hit != null) {
        issues.add('$path:${i + 1}: direct io ($hit)');
      }
    }
  }
  return issues;
}

String? _firstHit(String line) {
  for (final RegExp pattern in _patterns) {
    final RegExpMatch? match = pattern.firstMatch(line);
    if (match != null) {
      return match[0];
    }
  }
  return null;
}

bool _exempt(String path) =>
    isGenerated(path) ||
    path.startsWith('lib/src/workspace/data/') ||
    path == 'lib/src/core/layout/direct_io_rules.dart';
