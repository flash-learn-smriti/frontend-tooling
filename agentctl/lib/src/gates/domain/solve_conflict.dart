import 'package:yaml/yaml.dart';

import '../../workspace/domain/shell.dart';
import '../../workspace/domain/workspace.dart';

const _marker = 'version solving failed';
const _maxLines = 40;

/// Whether [text] reports that pub could not solve the workspace.
bool unresolvable(String text) => text.contains(_marker);

/// The conflict report of a failed pub call in [dir] over [names]; null
/// unless [output] is a version-solving failure.
String? solveConflict(
  Workspace ws, {
  required String dir,
  required List<String> names,
  required String output,
}) {
  if (!unresolvable(output)) return null;
  final pins = <String>[];
  for (final member in ws.members()) {
    if (member == dir) continue;
    _scan(
      ws,
      '$member/pubspec.yaml',
      '$member/pubspec.yaml:',
      const ['dependencies', 'dev_dependencies'],
      names,
      pins,
    );
  }
  _scan(
    ws,
    'pubspec.yaml',
    'pubspec.yaml:',
    const ['dependencies', 'dev_dependencies'],
    names,
    pins,
  );
  _scan(
    ws,
    'pubspec.yaml',
    'pubspec.yaml dependency_overrides:',
    const ['dependency_overrides'],
    names,
    pins,
  );
  final joined = names.join(', ');
  final lines = output.split('\n');
  final start = lines.indexWhere((l) => l.trim().startsWith('Because'));
  final text = start < 0
      ? tail(output, 15)
      : lines.skip(start).take(_maxLines).join('\n');
  return [
    'version solving failed (a plan defect, not an outage)',
    if (pins.isEmpty)
      'No other pubspec lists $joined; the conflict is transitive: '
          "see pub's output."
    else ...[
      'Other pubspecs that list $joined:',
      ...pins,
    ],
    'pub:',
    text,
  ].join('\n');
}

void _scan(
  Workspace ws,
  String file,
  String label,
  List<String> sections,
  List<String> names,
  List<String> pins,
) {
  if (!ws.exists(file)) return;
  final Object? doc;
  try {
    doc = loadYaml(ws.read(file));
  } on Object {
    return;
  }
  if (doc is! Map) return;
  for (final section in sections) {
    final deps = doc[section];
    if (deps is! Map) continue;
    for (final name in names) {
      final value = deps[name];
      if (value is String) pins.add('- $label $name $value');
    }
  }
}
