import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

part 'docs_check_stale.dart';

String get vaultRoot => HostProfile.current.vaultDir;

Set<String> get _topFolders =>
    HostProfile.current.vaultFolders ?? _defaultFolders;

const Set<String> _defaultFolders = <String>{
  '_templates',
  'bases',
  'guides',
  'lessons',
  'maps',
  'milestones',
  'sources',
  'specs',
  'workflow',
};
const List<String> _sourceKinds = <String>[
  'article',
  'doc',
  'paper',
  'probe',
  'video',
];

Set<String> get _staleExempt => <String>{
  HostProfile.current.agentctlPath(
    'lib/src/gates/presentation/docs_check.dart',
  ),
  HostProfile.current.agentctlPath(
    'test/gates/presentation/docs_check_test.dart',
  ),
};

final RegExp _staleDocs = RegExp(r'(?<![\w/])agent_docs[/]');
final RegExp _staleSpecs = RegExp(r'(?<![\w/\[:])specs[/](?![^\s]*/notes/)');

// ponytail: Spells the retired folder name without its slash, so this file
// passes the repo-wide guard for retired doc paths.
const String _retiredDocs = 'agent_docs';
const String _retiredSpecs = 'specs';

final RegExp _wikilink = RegExp(r'!?\[\[([^\]]+)\]\]');
final RegExp _fence = RegExp(r'^\s*(```|~~~)');
final RegExp _inlineCode = RegExp(r'`[^`\n]*`');
final RegExp _comment = RegExp('<!--.*?-->', dotAll: true);
final RegExp _heading = RegExp(r'^#{1,6}\s+(.+?)\s*#*\s*$');
final RegExp _stepFile = RegExp(r'^\d\d-\d\d-[a-z0-9_-]+\.md$');
final RegExp _frontmatter = RegExp(r'^---\r?\n(.*?)\r?\n---', dotAll: true);

Future<GateResult> docsCheck(Workspace ws, GitRepositoryInterface git) async {
  final List<String> issues = <String>[];
  final List<String> files = _vaultFiles(ws, issues);

  final Map<String, List<String>> byName = <String, List<String>>{};
  for (final String f in files) {
    byName.putIfAbsent(_noteName(f), () => <String>[]).add(f);
  }
  for (final MapEntry<String, List<String>> e in byName.entries) {
    final List<String> outsideSpecs = <String>[
      for (final String f in e.value)
        if (!f.startsWith('${HostProfile.current.specsDir}/')) f,
    ];
    if (outsideSpecs.length > 1) {
      issues.add('duplicate note name "${e.key}": ${outsideSpecs.join(', ')}');
    }
  }

  for (final String f in files) {
    _checkPlacement(ws, f, issues);
    if (f.endsWith('.canvas')) {
      _checkCanvas(ws, f, issues);
    }
    if (!f.endsWith('.md') || f.endsWith('.excalidraw.md')) {
      continue;
    }
    final String text = ws.read(f);
    _checkFrontmatter(f, text, issues);
    if (!f.startsWith('$vaultRoot/_templates/')) {
      _checkLinks(ws, f, text, files, byName, issues);
    }
  }

  await _checkStalePaths(ws, git, issues);

  return GateResult(
    'docs-check',
    ok: issues.isEmpty,
    summary: issues.isEmpty
        ? 'docs vault clean (${files.length} files)'
        : '${issues.length} docs issue(s)',
    data: <String, Object?>{'issues': issues.take(20).toList()},
    details: <String, Object?>{'issues': issues},
  );
}

List<String> _vaultFiles(Workspace ws, List<String> issues) {
  final String root = ws.abs(vaultRoot);
  if (ws.files.type(root) != EntryType.directory) {
    return const <String>[];
  }
  final List<String> out = <String>[];
  for (final FileEntry e in ws.files.list(root).orThrow()) {
    final String name = p.basename(e.path);
    if (name.startsWith('.')) {
      continue;
    }
    if (e.type == EntryType.file) {
      out.add('$vaultRoot/$name');
    } else if (e.type == EntryType.directory) {
      if (!_topFolders.contains(name)) {
        issues.add(
          '$vaultRoot/$name: unknown top-level folder '
          '(allowed: ${(_topFolders.toList()..sort()).join(', ')})',
        );
      }
      for (final FileEntry f
          in ws.files.list(e.path, recursive: true).orThrow()) {
        if (f.type != EntryType.file) {
          continue;
        }
        final String rel = p.posix.joinAll(
          p.split(p.relative(f.path, from: ws.root)),
        );
        if (!p.split(rel).any((String s) => s.startsWith('.'))) {
          out.add(rel);
        }
      }
    }
  }
  return out..sort();
}

String _noteName(String path) {
  final String base = p.basename(path);
  return base.endsWith('.md') ? base.substring(0, base.length - 3) : base;
}

void _checkPlacement(Workspace ws, String f, List<String> issues) {
  final List<String> parts = p.split(f);
  final String? top = parts.length > 2 ? parts[1] : null;
  final String base = parts.last;
  final bool isNote = base.endsWith('.md') && !base.endsWith('.excalidraw.md');
  final bool isData = base.endsWith('.base') || base.endsWith('.canvas');

  if (!isNote &&
      !isData &&
      top != '_templates' &&
      parts[parts.length - 2] != 'assets') {
    issues.add('$f: attachments belong in an assets/ folder');
  }
  if (top == null && base != 'home.md') {
    issues.add('$f: only home.md may sit at the vault root');
  }
  if (base.endsWith('.base') && top != 'bases') {
    issues.add('$f: .base files belong in bases/');
  }
  if (base.endsWith('.canvas') && top != 'maps') {
    issues.add('$f: canvases belong in maps/');
  }
  if (base.endsWith('.excalidraw.md') && top != '_templates') {
    final String svg = '${base.substring(0, base.length - 3)}.svg';
    if (!ws.exists(p.posix.join(p.dirname(f), svg))) {
      issues.add('$f: drawing has no exported $svg beside it');
    }
  }
  if (top == 'specs' &&
      parts.length == 6 &&
      parts[3] == 'chains' &&
      !_stepFile.hasMatch(base)) {
    issues.add('$f: chain folders hold only CC-SS-slug.md step files');
  }
}

void _checkCanvas(Workspace ws, String f, List<String> issues) {
  Object? json;
  try {
    json = jsonDecode(ws.read(f));
  } on FormatException catch (e) {
    issues.add('$f: not valid JSON Canvas (${e.message})');
    return;
  }
  final dynamic nodes = json is Map ? json['nodes'] : null;
  if (nodes is! List) {
    return;
  }
  for (final dynamic n in nodes) {
    if (n is Map && n['type'] == 'file') {
      final String file = '${n['file']}';
      if (!ws.exists('$vaultRoot/$file')) {
        issues.add('$f: file node "$file" does not exist');
      }
    }
  }
}

void _checkFrontmatter(String f, String text, List<String> issues) {
  final List<String> parts = p.split(f);
  if (parts.length != 3) {
    return;
  }
  final String folder = parts[1];
  if (folder != 'sources' && folder != 'milestones') {
    return;
  }

  final RegExpMatch? m = _frontmatter.firstMatch(text);
  Map<Object?, Object?> fields = const <Object?, Object?>{};
  if (m != null) {
    try {
      final dynamic yaml = loadYaml(m[1]!);
      if (yaml is Map) {
        fields = yaml;
      }
    } on YamlException catch (e) {
      issues.add('$f: frontmatter YAML: ${e.message}');
      return;
    }
  }
  void require(String key) {
    if (fields[key] == null) {
      issues.add('$f: frontmatter is missing "$key"');
    }
  }

  void tagged(String tag) {
    final Object? tags = fields['tags'];
    if (tags is! List || !tags.contains(tag)) {
      issues.add('$f: tags must include "$tag"');
    }
  }

  if (folder == 'milestones') {
    for (final String key in <String>['slug', 'title', 'start', 'features']) {
      require(key);
    }
    tagged('milestone');
  } else {
    if (fields['url'] == null && fields['origin'] == null) {
      issues.add('$f: frontmatter needs "url" or "origin"');
    }
    for (final String key in <String>['captured', 'kind', 'informs']) {
      require(key);
    }
    final Object? kind = fields['kind'];
    if (kind != null && !_sourceKinds.contains('$kind')) {
      issues.add('$f: kind "$kind" is not one of ${_sourceKinds.join(', ')}');
    }
    tagged('source');
  }
}

void _checkLinks(
  Workspace ws,
  String f,
  String text,
  List<String> files,
  Map<String, List<String>> byName,
  List<String> issues,
) {
  bool inFence = false;
  final List<String> lines = const LineSplitter().convert(
    text.replaceAllMapped(
      _comment,
      (Match m) => '\n' * '\n'.allMatches(m[0]!).length,
    ),
  );
  for (final String line in lines) {
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
      continue;
    }
    if (inFence) {
      continue;
    }
    for (final RegExpMatch m in _wikilink.allMatches(
      line.replaceAll(_inlineCode, ''),
    )) {
      final String raw = m[1]!;
      // ponytail: Obsidian escapes the alias pipe in table cells as `\|`, so
      // the backslash is stripped from the link target.
      final String target = raw.split('|').first.replaceAll(r'\', '');
      final int hash = target.indexOf('#');
      final String name = hash < 0 ? target : target.substring(0, hash);
      final String? anchor = hash < 0 ? null : target.substring(hash + 1);

      final String resolved;
      if (name.isEmpty) {
        resolved = f;
      } else {
        final List<String> candidates = _resolve(name, files, byName);
        if (candidates.isEmpty) {
          issues.add('$f: [[$raw]] does not resolve');
          continue;
        }
        if (candidates.length > 1) {
          issues.add(
            '$f: [[$raw]] is ambiguous (${candidates.join(', ')}); '
            'qualify it with its path',
          );
          continue;
        }
        resolved = candidates.single;
      }
      if (anchor == null ||
          anchor.startsWith('^') ||
          !resolved.endsWith('.md')) {
        continue;
      }
      final String heading = anchor.split('#').last;
      if (!_headings(ws.read(resolved)).contains(_norm(heading))) {
        issues.add('$f: [[$raw]] has no heading "$heading"');
      }
    }
  }
}

List<String> _resolve(
  String name,
  List<String> files,
  Map<String, List<String>> byName,
) {
  final String bare = name.endsWith('.md')
      ? name.substring(0, name.length - 3)
      : name;
  if (!bare.contains('/')) {
    return byName[bare] ?? const <String>[];
  }
  return <String>[
    for (final String f in files)
      if (_matchesPath(f.substring(vaultRoot.length + 1), bare)) f,
  ];
}

bool _matchesPath(String rel, String target) {
  final String noExt = rel.endsWith('.md')
      ? rel.substring(0, rel.length - 3)
      : rel;
  return noExt == target || noExt.endsWith('/$target');
}

Set<String> _headings(String text) {
  final Set<String> out = <String>{};
  bool inFence = false;
  for (final String line in const LineSplitter().convert(text)) {
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
    }
    if (inFence) {
      continue;
    }
    final RegExpMatch? m = _heading.firstMatch(line);
    if (m != null) {
      out.add(_norm(m[1]!));
    }
  }
  return out;
}

String _norm(String heading) => heading
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();
