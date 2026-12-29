import 'package:yaml/yaml.dart';

typedef PubspecKey = ({int line, String name, Object? value});

final RegExp _keyLine = RegExp(r'^  ([A-Za-z0-9_]+)\s*:');

List<PubspecKey>? pubspecSectionKeys(
  YamlMap doc,
  List<String> lines,
  String section,
) {
  final Object? deps = doc[section];
  final int start = lines.indexOf('$section:');
  if (deps is! YamlMap || start < 0) {
    return null;
  }
  final List<PubspecKey> keys = <PubspecKey>[];
  for (int i = start + 1; i < lines.length; i++) {
    final String line = lines[i];
    if (_leavesSection(line)) {
      break;
    }
    final RegExpMatch? m = _keyLine.firstMatch(line);
    if (m == null) {
      continue;
    }
    final String name = m.group(1)!;
    keys.add((line: i, name: name, value: deps[name]));
  }
  return keys;
}

bool _leavesSection(String line) =>
    line.isNotEmpty && !line.startsWith(' ') && !line.startsWith('#');
