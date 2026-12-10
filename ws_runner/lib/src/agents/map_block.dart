import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/lib_sources.dart';

const String _kTodo = 'TODO describe';
final RegExp _dirLine = RegExp(r'^- `([^`]+)`$');
final RegExp _fileLine = RegExp(r'^  - `([^`]+)` — (.*)$');

List<String> mapLines(
  String packageDir,
  Map<String, String> files,
  List<String> previous,
) {
  final String srcPrefix = '$packageDir/lib/src/';
  final Map<String, String> known = _previousDescriptions(previous);
  final Map<String, List<String>> byDir = <String, List<String>>{};
  for (final String key in files.keys) {
    if (!key.startsWith(srcPrefix) || !isDartSource(key)) {
      continue;
    }
    final String rel = key.substring(srcPrefix.length);
    final String dir = p.posix.dirname(rel);
    final String label = dir == '.' ? 'src/' : 'src/$dir/';
    byDir.putIfAbsent(label, () => <String>[]).add(p.posix.basename(rel));
  }
  final List<String> lines = <String>[];
  for (final String label in byDir.keys.toList()..sort()) {
    lines.add('- `$label`');
    final List<String> names = byDir[label]!..sort();
    for (final String name in names) {
      final String description = known['$label$name'] ?? _kTodo;
      lines.add('  - `$name` — $description');
    }
  }
  return lines;
}

Map<String, String> _previousDescriptions(List<String> previous) {
  final Map<String, String> out = <String, String>{};
  String dir = '';
  for (final String line in previous) {
    final RegExpMatch? dirMatch = _dirLine.firstMatch(line);
    if (dirMatch != null) {
      dir = dirMatch.group(1)!;
      continue;
    }
    final RegExpMatch? fileMatch = _fileLine.firstMatch(line);
    if (fileMatch != null && dir.isNotEmpty) {
      out['$dir${fileMatch.group(1)}'] = fileMatch.group(2)!;
    }
  }
  return out;
}
