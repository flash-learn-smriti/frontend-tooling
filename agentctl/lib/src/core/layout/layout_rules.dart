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
      final String? uri = _directive.firstMatch(lines[i])?.group(1);
      if (uri == null) {
        continue;
      }
      final String target;
      if (uri.startsWith('package:agentctl/')) {
        target = 'lib/${uri.substring('package:agentctl/'.length)}';
      } else if (uri.contains(':')) {
        continue;
      } else {
        target = p.posix.normalize(p.posix.join(p.posix.dirname(path), uri));
      }
      final ({String area, String? layer})? to = _areaOf(target);
      if (to == null) {
        continue;
      }
      String? reason;
      if (core) {
        if (path.startsWith('lib/src/core/di/')) {
          continue;
        }
        if (path.startsWith('lib/src/core/cli/')) {
          if (to.layer != 'domain') {
            reason = "core/cli imports an area's non-domain file $target";
          }
        } else {
          reason = 'core imports area file $target';
        }
      } else if (to.area != from!.area) {
        if (to.layer != 'domain') {
          reason = "imports another area's non-domain file $target";
        }
      } else if (from.layer == 'domain' &&
          (to.layer == 'data' || to.layer == 'presentation')) {
        reason = 'domain imports ${to.layer} file $target';
      } else if (from.layer == 'presentation' && to.layer == 'data') {
        reason = 'presentation imports data file $target';
      }
      if (reason != null) {
        issues.add('$path:${i + 1}: $reason');
      }
    }
  }
  return issues;
}

List<String> placementIssues(Iterable<String> paths) {
  final List<String> issues = <String>[];
  final Set<String> unknown = <String>{};
  for (final String path in paths) {
    if (isGenerated(path)) {
      continue;
    }
    final List<String> parts = p.posix.split(path);
    if (parts.length < 3 || parts[0] != 'lib' || parts[1] != 'src') {
      continue;
    }
    if (parts.length == 3) {
      issues.add('$path: not in core or an area');
      continue;
    }
    final String folder = parts[2];
    if (folder == 'core') {
      continue;
    }
    if (!areas.contains(folder)) {
      if (unknown.add(folder)) {
        issues.add('lib/src/$folder: not core or an area');
      }
    } else if (parts.length < 5 || !_layers.contains(parts[3])) {
      issues.add('$path: not under domain/, data/ or presentation/');
    }
  }
  return issues;
}
