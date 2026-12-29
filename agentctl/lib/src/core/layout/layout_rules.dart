import 'package:agentctl/src/core/dart_source.dart' show isGenerated;
import 'package:path/path.dart' as p;

const List<String> areas = <String>[
  'plan',
  'gates',
  'chain',
  'agents',
  'github',
  'workspace',
  'reporting',
  'feature',
];

const List<String> _layers = <String>['domain', 'data', 'presentation'];

final RegExp _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
);

({String area, String? layer})? _areaOf(String path) {
  final List<String> parts = p.posix.split(path);
  if (parts.length < 4 || parts[0] != 'lib' || parts[1] != 'src') {
    return null;
  }
  if (!areas.contains(parts[2])) {
    return null;
  }
  final String? layer = parts.length > 4 && _layers.contains(parts[3])
      ? parts[3]
      : null;
  return (area: parts[2], layer: layer);
}

List<String> importIssues(Map<String, String> sources) {
  final List<String> issues = <String>[];
  for (final MapEntry<String, String>(key: String path, value: String source)
      in sources.entries) {
    if (isGenerated(path)) {
      continue;
    }
    final ({String area, String? layer})? from = _areaOf(path);
    final bool core = path.startsWith('lib/src/core/');
    if (from == null && !core) {
      continue;
    }
    final List<String> lines = source.split('\n');
    for (int i = 0; i < lines.length; i++) {
      final String? reason = _importReason(path, lines[i], from, core);
      if (reason != null) {
        issues.add('$path:${i + 1}: $reason');
      }
    }
  }
  return issues;
}

String? _importReason(
  String path,
  String line,
  ({String area, String? layer})? from,
  bool core,
) {
  final String? uri = _directive.firstMatch(line)?.group(1);
  if (uri == null) {
    return null;
  }
  final String? target = _importTarget(path, uri);
  if (target == null) {
    return null;
  }
  final ({String area, String? layer})? to = _areaOf(target);
  if (to == null) {
    return null;
  }
  if (core) {
    return _coreReason(path, target, to);
  }
  return _areaReason(from!, to, target);
}

String? _importTarget(String path, String uri) {
  if (uri.startsWith('package:agentctl/')) {
    return 'lib/${uri.substring('package:agentctl/'.length)}';
  }
  if (uri.contains(':')) {
    return null;
  }
  return p.posix.normalize(p.posix.join(p.posix.dirname(path), uri));
}

String? _coreReason(
  String path,
  String target,
  ({String area, String? layer}) to,
) {
  if (path.startsWith('lib/src/core/di/')) {
    return null;
  }
  if (!path.startsWith('lib/src/core/cli/')) {
    return 'core imports area file $target';
  }
  if (to.layer == 'domain') {
    return null;
  }
  return "core/cli imports an area's non-domain file $target";
}

String? _areaReason(
  ({String area, String? layer}) from,
  ({String area, String? layer}) to,
  String target,
) {
  if (to.area != from.area) {
    return to.layer == 'domain'
        ? null
        : "imports another area's non-domain file $target";
  }
  if (from.layer == 'domain' &&
      (to.layer == 'data' || to.layer == 'presentation')) {
    return 'domain imports ${to.layer} file $target';
  }
  if (from.layer == 'presentation' && to.layer == 'data') {
    return 'presentation imports data file $target';
  }
  return null;
}

List<String> placementIssues(Iterable<String> paths) {
  final List<String> issues = <String>[];
  final Set<String> unknown = <String>{};
  for (final String path in paths) {
    final String? issue = _placementIssue(path, unknown);
    if (issue != null) {
      issues.add(issue);
    }
  }
  return issues;
}

String? _placementIssue(String path, Set<String> unknown) {
  if (isGenerated(path)) {
    return null;
  }
  final List<String> parts = p.posix.split(path);
  if (parts.length < 3 || parts[0] != 'lib' || parts[1] != 'src') {
    return null;
  }
  return _folderIssue(path, parts, unknown);
}

String? _folderIssue(String path, List<String> parts, Set<String> unknown) {
  if (parts.length == 3) {
    return '$path: not in core or an area';
  }
  final String folder = parts[2];
  if (folder == 'core') {
    return null;
  }
  if (!areas.contains(folder)) {
    return unknown.add(folder) ? 'lib/src/$folder: not core or an area' : null;
  }
  if (parts.length < 5 || !_layers.contains(parts[3])) {
    return '$path: not under domain/, data/ or presentation/';
  }
  return null;
}
