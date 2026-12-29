import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/directive_cache.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _flutterSdk = RegExp(r'sdk:\s*flutter\b');

/// `smriti/pure-entry`: nothing reachable through imports and exports from
/// a pure entry point (the configured entry files and every member under a
/// configured pure root) reaches
/// `package:flutter/`, `dart:ui` or a Flutter-only workspace package (one
/// whose `pubspec.yaml` depends on the Flutter SDK). Reported at the last
/// import before the Flutter one: in the file that imports a file importing
/// Flutter, or imports it itself.
class PureEntryRule extends LintRule {
  PureEntryRule({DirectiveCache? cache, PureEntryConfig? config})
    : _directives = cache,
      _hostConfig = config;

  final DirectiveCache? _directives;
  final PureEntryConfig? _hostConfig;

  Map<String, List<LintViolation>> _byPath =
      const <String, List<LintViolation>>{};

  @override
  String get id => 'smriti/pure-entry';

  @override
  String get guide => architectureLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/pure-entry',
    'package:flutter/',
    'dart:ui',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) =>
      _hostConfig != null &&
      ((HostLayout.inMemberRoot(path) && path.endsWith('.dart')) ||
          isPubspecPath(path));

  @override
  void prepare(Map<String, String> sources) {
    _byPath = <String, List<LintViolation>>{};
    final PureEntryConfig? config = _hostConfig;
    if (config == null) {
      return;
    }
    final _PureScan scan = _PureScan(
      sources: sources,
      cache: _directives,
      packages: <String, String>{
        ...packageDirsByConvention(sources.keys),
        ...packageDirsOf(sources),
      },
      flutterMembers: _flutterMembersOf(sources),
    );
    for (final (String path, int line, String reason) in scan.run(
      _startingPoints(config, sources.keys),
    )) {
      (_byPath[path] ??= <LintViolation>[]).add(
        violation(
          path,
          line,
          'pure Dart reaches Flutter: $reason; import a pure library '
          'instead',
        ),
      );
    }
    _directives
      ?..retainWhere(sources.containsKey)
      ..save();
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => _byPath[path] ?? const <LintViolation>[];
}

Set<String> _flutterMembersOf(Map<String, String> sources) => <String>{
  for (final MapEntry<String, String> e in sources.entries)
    if (isPubspecPath(e.key) && _flutterSdk.hasMatch(e.value))
      p.posix.dirname(e.key),
};

List<String> _startingPoints(PureEntryConfig config, Iterable<String> paths) =>
    <String>[
      for (final String path in paths)
        if (_isPureStart(path, config)) path,
    ];

bool _isPureStart(String path, PureEntryConfig config) =>
    _inPureRoot(path, config) || config.entryPoints.contains(path);

bool _inPureRoot(String path, PureEntryConfig config) => config.pureRoots.any(
  (String r) => path.startsWith(r) && path.endsWith('.dart'),
);

bool _isFlutterImport(String uri) =>
    uri == 'dart:ui' ||
    uri.startsWith('package:flutter/') ||
    uri.startsWith('package:flutter_') ||
    uri.startsWith('package:sky_engine/');

class _PureScan {
  _PureScan({
    required this.sources,
    required this.cache,
    required this.packages,
    required this.flutterMembers,
  });

  final Map<String, String> sources;
  final DirectiveCache? cache;
  final Map<String, String> packages;
  final Set<String> flutterMembers;

  final Map<String, List<(String, int)>> _edges =
      <String, List<(String, int)>>{};
  final Map<String, String?> _members = <String, String?>{};
  final Map<String, String?> _hits = <String, String?>{};

  List<(String, int, String)> run(List<String> starts) {
    final List<(String, int, String)> found = <(String, int, String)>[];
    final List<String> queue = starts;
    final Set<String> seen = queue.toSet();
    while (queue.isNotEmpty) {
      final String path = queue.removeLast();
      for (final (String, int) d in _edgesOf(path)) {
        final String? target = resolveUri(path, d.$1, packageDirs: packages);
        final String? reason = _reasonFor(path, d.$1, target);
        if (reason != null) {
          found.add((path, d.$2, reason));
        } else if (target != null &&
            sources.containsKey(target) &&
            seen.add(target)) {
          queue.add(target);
        }
      }
    }
    return found;
  }

  List<(String, int)> _edgesOf(String path) =>
      _edges[path] ??= _readEdges(path);

  List<(String, int)> _readEdges(String path) {
    final String? source = sources[path];
    if (source == null) {
      return const <(String, int)>[];
    }
    final DirectiveCache? directives = cache;
    if (directives != null) {
      return directives.directivesFor(path, source);
    }
    return <(String, int)>[
      for (final UriDirective d in directivesOf(parseDart(path, source)))
        (d.uri, d.line),
    ];
  }

  String? _memberOf(String path) =>
      _members.putIfAbsent(path, () => memberDir(path));

  String? _direct(String from, String uri) {
    if (_isFlutterImport(uri)) {
      return uri;
    }
    final String? target = resolveUri(from, uri, packageDirs: packages);
    final String? member = target == null ? null : _memberOf(target);
    if (member != null &&
        member != _memberOf(from) &&
        flutterMembers.contains(member)) {
      return '$uri (Flutter-only `${p.posix.basename(member)}`)';
    }
    return null;
  }

  String? _directly(String path) => _hits.putIfAbsent(path, () {
    for (final (String, int) d in _edgesOf(path)) {
      final String? hit = _direct(path, d.$1);
      if (hit != null) {
        return hit;
      }
    }
    return null;
  });

  String? _reasonFor(String path, String uri, String? target) {
    final String? hit = _direct(path, uri);
    if (hit != null) {
      return hit;
    }
    if (target == null || !sources.containsKey(target)) {
      return null;
    }
    final String? indirect = _directly(target);
    return indirect == null ? null : '$uri → $indirect';
  }
}
