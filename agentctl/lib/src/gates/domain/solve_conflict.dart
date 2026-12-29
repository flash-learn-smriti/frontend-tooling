import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:yaml/yaml.dart';

const String _marker = 'version solving failed';
const int _maxLines = 40;

bool unresolvable(String text) => text.contains(_marker);

String? solveConflict(
  Workspace ws, {
  required String dir,
  required List<String> names,
  required String output,
}) {
  if (!unresolvable(output)) {
    return null;
  }
  final List<String> pins = <String>[];
  for (final String member in ws.members()) {
    if (member == dir) {
      continue;
    }
    pins.addAll(
      _scan(ws, '$member/pubspec.yaml', '$member/pubspec.yaml:', const <String>[
        'dependencies',
        'dev_dependencies',
      ], names),
    );
  }
  pins
    ..addAll(
      _scan(ws, 'pubspec.yaml', 'pubspec.yaml:', const <String>[
        'dependencies',
        'dev_dependencies',
      ], names),
    )
    ..addAll(
      _scan(
        ws,
        'pubspec.yaml',
        'pubspec.yaml dependency_overrides:',
        const <String>['dependency_overrides'],
        names,
      ),
    );
  final String joined = names.join(', ');
  final List<String> lines = output.split('\n');
  final int start = lines.indexWhere(
    (String l) => l.trim().startsWith('Because'),
  );
  final String text = start < 0
      ? tail(output, 15)
      : lines.skip(start).take(_maxLines).join('\n');
  return <String>[
    'version solving failed (a plan defect, not an outage)',
    if (pins.isEmpty)
      'No other pubspec lists $joined; the conflict is transitive: '
          "see pub's output."
    else ...<String>['Other pubspecs that list $joined:', ...pins],
    'pub:',
    text,
  ].join('\n');
}

List<String> _scan(
  Workspace ws,
  String file,
  String label,
  List<String> sections,
  List<String> names,
) => _pinLines(_loadManifest(ws, file), label, sections, names);

Object? _loadManifest(Workspace ws, String file) {
  if (!ws.exists(file)) {
    return null;
  }
  try {
    return loadYaml(ws.read(file));
  } on Object {
    return null;
  }
}

List<String> _pinLines(
  Object? doc,
  String label,
  List<String> sections,
  List<String> names,
) {
  final List<String> pins = <String>[];
  if (doc is! Map) {
    return pins;
  }
  for (final String section in sections) {
    final dynamic deps = doc[section];
    if (deps is! Map) {
      continue;
    }
    for (final String name in names) {
      final dynamic value = deps[name];
      if (value is String) {
        pins.add('- $label $name $value');
      }
    }
  }
  return pins;
}
