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
    final Map<String, String> packages = <String, String>{
      ...packageDirsByConvention(sources.keys),
      ...packageDirsOf(sources),
    };
    final Set<String> flutterMembers = <String>{
      for (final MapEntry<String, String> e in sources.entries)
        if (isPubspecPath(e.key) && _flutterSdk.hasMatch(e.value))
          p.posix.dirname(e.key),
    };
    final Map<String, List<(String, int)>> edges =
        <String, List<(String, int)>>{};
    final DirectiveCache? cache = _directives;
    List<(String, int)> edgesOf(String path) =>
        edges[path] ??= sources[path] == null
        ? const <(String, int)>[]
        : cache != null
        ? cache.directivesFor(path, sources[path]!)
        : <(String, int)>[
            for (final UriDirective d in directivesOf(
              parseDart(path, sources[path]!),
            ))
              (d.uri, d.line),
          ];

    final Map<String, String?> members = <String, String?>{};
    String? memberOf(String path) =>
        members.putIfAbsent(path, () => memberDir(path));

    String? direct(String from, String uri) {
      if (uri == 'dart:ui' ||
          uri.startsWith('package:flutter/') ||
          uri.startsWith('package:flutter_') ||
          uri.startsWith('package:sky_engine/')) {
        return uri;
      }
      final String? target = resolveUri(from, uri, packageDirs: packages);
      final String? member = target == null ? null : memberOf(target);
      if (member != null &&
          member != memberOf(from) &&
          flutterMembers.contains(member)) {
        return '$uri (Flutter-only `${p.posix.basename(member)}`)';
      }
      return null;
    }

    final Map<String, String?> hits = <String, String?>{};
    String? directly(String path) => hits.putIfAbsent(path, () {
      for (final (String, int) d in edgesOf(path)) {
        final String? hit = direct(path, d.$1);
        if (hit != null) {
          return hit;
        }
      }
      return null;
    });

    final List<String> queue = <String>[
      for (final String path in sources.keys)
        if (config.pureRoots.any(
              (String r) => path.startsWith(r) && path.endsWith('.dart'),
            ) ||
            config.entryPoints.contains(path))
          path,
    ];
    final Set<String> seen = queue.toSet();
    while (queue.isNotEmpty) {
      final String path = queue.removeLast();
      for (final (String, int) d in edgesOf(path)) {
        final String? t = resolveUri(path, d.$1, packageDirs: packages);
        final String? reason =
            direct(path, d.$1) ??
            (t != null && sources.containsKey(t) && directly(t) != null
                ? '${d.$1} → ${directly(t)}'
                : null);
        if (reason != null) {
          (_byPath[path] ??= <LintViolation>[]).add(
            violation(
              path,
              d.$2,
              'pure Dart reaches Flutter: $reason; import a pure library '
              'instead',
            ),
          );
        } else if (t != null && sources.containsKey(t) && seen.add(t)) {
          queue.add(t);
        }
      }
    }
    cache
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
