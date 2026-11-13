import 'dart:convert';

import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/workspace.dart';

/// The Obsidian vault; the conventions are in `docs/guides/documentation.md`.
const vaultRoot = 'docs';

const _topFolders = {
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
const _sourceKinds = ['article', 'doc', 'paper', 'probe', 'video'];

/// This checker and its test spell out the retired paths on purpose.
const _staleExempt = {
  'tool/agentctl/lib/src/gates/presentation/docs_check.dart',
  'tool/agentctl/test/gates/presentation/docs_check_test.dart',
};

/// Inside the vault a `specs` path is vault-relative, and `<sha>:specs/` names a
/// file in history, so neither is stale. Nor is a spec note's link path
/// (`specs/<topic>/notes/<name>`), which is vault-relative too.
final _staleDocs = RegExp(r'(?<![\w/])agent_docs[/]');
final _staleSpecs = RegExp(r'(?<![\w/\[:])specs[/](?![^\s]*/notes/)');

// The retired folders, never spelled with their slash here, so this file
// passes the guard under a checker built before [_staleExempt] last moved.
const _retiredDocs = 'agent_docs';
const _retiredSpecs = 'specs';

final _wikilink = RegExp(r'!?\[\[([^\]]+)\]\]');
final _fence = RegExp(r'^\s*(```|~~~)');
final _inlineCode = RegExp(r'`[^`\n]*`');
final _comment = RegExp(r'<!--.*?-->', dotAll: true);
final _heading = RegExp(r'^#{1,6}\s+(.+?)\s*#*\s*$');
final _stepFile = RegExp(r'^\d\d-\d\d-[a-z0-9_-]+\.md$');
final _frontmatter = RegExp(r'^---\r?\n(.*?)\r?\n---', dotAll: true);

/// Links, names, placement and frontmatter across the vault, plus a
/// repository-wide guard against the retired doc paths.
Future<GateResult> docsCheck(Workspace ws, GitRepositoryInterface git) async {
  final issues = <String>[];
  final files = _vaultFiles(ws, issues);

  final byName = <String, List<String>>{};
  for (final f in files) {
    byName.putIfAbsent(_noteName(f), () => []).add(f);
  }
  for (final e in byName.entries) {
    final outsideSpecs = [
      for (final f in e.value)
        if (!f.startsWith('$vaultRoot/specs/')) f,
    ];
    if (outsideSpecs.length > 1) {
      issues.add('duplicate note name "${e.key}": ${outsideSpecs.join(', ')}');
    }
  }

  for (final f in files) {
    _checkPlacement(ws, f, issues);
    if (f.endsWith('.canvas')) _checkCanvas(ws, f, issues);
    if (!f.endsWith('.md') || f.endsWith('.excalidraw.md')) continue;
    final text = ws.read(f);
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
    data: {'issues': issues.take(20).toList()},
    details: {'issues': issues},
  );
}

/// Vault-relative files, hidden folders skipped; unknown top-level folders
/// are reported.
List<String> _vaultFiles(Workspace ws, List<String> issues) {
  final root = ws.abs(vaultRoot);
  if (ws.files.type(root) != EntryType.directory) return const [];
  final out = <String>[];
  for (final e in ws.files.list(root).orThrow()) {
    final name = p.basename(e.path);
    if (name.startsWith('.')) continue;
    if (e.type == EntryType.file) {
      out.add('$vaultRoot/$name');
    } else if (e.type == EntryType.directory) {
      if (!_topFolders.contains(name)) {
        issues.add(
          '$vaultRoot/$name: unknown top-level folder '
          '(allowed: ${(_topFolders.toList()..sort()).join(', ')})',
        );
      }
      for (final f in ws.files.list(e.path, recursive: true).orThrow()) {
        if (f.type != EntryType.file) continue;
        final rel = p.posix.joinAll(p.split(p.relative(f.path, from: ws.root)));
        if (!p.split(rel).any((s) => s.startsWith('.'))) out.add(rel);
      }
    }
  }
  return out..sort();
}

/// What a wikilink names: the file name, without `.md` for notes.
String _noteName(String path) {
  final base = p.basename(path);
  return base.endsWith('.md') ? base.substring(0, base.length - 3) : base;
}

void _checkPlacement(Workspace ws, String f, List<String> issues) {
  final parts = p.split(f);
  final top = parts.length > 2 ? parts[1] : null;
  final base = parts.last;
  final isNote = base.endsWith('.md') && !base.endsWith('.excalidraw.md');
  final isData = base.endsWith('.base') || base.endsWith('.canvas');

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
    final svg = '${base.substring(0, base.length - 3)}.svg';
    if (!ws.exists(p.posix.join(p.dirname(f), svg))) {
      issues.add('$f: drawing has no exported $svg beside it');
    }
  }
  // docs/specs/<topic>/chains/<NN-slug>/<file>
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
  final nodes = json is Map ? json['nodes'] : null;
  if (nodes is! List) return;
  for (final n in nodes) {
    if (n is Map && n['type'] == 'file') {
      final file = '${n['file']}';
      if (!ws.exists('$vaultRoot/$file')) {
        issues.add('$f: file node "$file" does not exist');
      }
    }
  }
}

void _checkFrontmatter(String f, String text, List<String> issues) {
  final parts = p.split(f);
  if (parts.length != 3) return;
  final folder = parts[1];
  if (folder != 'sources' && folder != 'milestones') return;

  final m = _frontmatter.firstMatch(text);
  Map<Object?, Object?> fields = const {};
  if (m != null) {
    try {
      final yaml = loadYaml(m[1]!);
      if (yaml is Map) fields = yaml;
    } on YamlException catch (e) {
      issues.add('$f: frontmatter YAML: ${e.message}');
      return;
    }
  }
  void require(String key) {
    if (fields[key] == null) issues.add('$f: frontmatter is missing "$key"');
  }

  void tagged(String tag) {
    final tags = fields['tags'];
    if (tags is! List || !tags.contains(tag)) {
      issues.add('$f: tags must include "$tag"');
    }
  }

  if (folder == 'milestones') {
    for (final key in ['slug', 'title', 'start', 'features']) {
      require(key);
    }
    tagged('milestone');
  } else {
    if (fields['url'] == null && fields['origin'] == null) {
      issues.add('$f: frontmatter needs "url" or "origin"');
    }
    for (final key in ['captured', 'kind', 'informs']) {
      require(key);
    }
    final kind = fields['kind'];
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
  var inFence = false;
  final lines = const LineSplitter().convert(
    text.replaceAllMapped(
      _comment,
      (m) => '\n' * '\n'.allMatches(m[0]!).length,
    ),
  );
  for (final line in lines) {
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
      continue;
    }
    if (inFence) continue;
    for (final m in _wikilink.allMatches(line.replaceAll(_inlineCode, ''))) {
      final raw = m[1]!;
      // `\|` escapes the alias pipe inside a table.
      final target = raw.split('|').first.replaceAll(r'\', '');
      final hash = target.indexOf('#');
      final name = hash < 0 ? target : target.substring(0, hash);
      final anchor = hash < 0 ? null : target.substring(hash + 1);

      final String resolved;
      if (name.isEmpty) {
        resolved = f;
      } else {
        final candidates = _resolve(name, files, byName);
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
      final heading = anchor.split('#').last;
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
  final bare = name.endsWith('.md') ? name.substring(0, name.length - 3) : name;
  if (!bare.contains('/')) return byName[bare] ?? const [];
  return [
    for (final f in files)
      if (_matchesPath(f.substring(vaultRoot.length + 1), bare)) f,
  ];
}

bool _matchesPath(String rel, String target) {
  final noExt = rel.endsWith('.md') ? rel.substring(0, rel.length - 3) : rel;
  return noExt == target || noExt.endsWith('/$target');
}

Set<String> _headings(String text) {
  final out = <String>{};
  var inFence = false;
  for (final line in const LineSplitter().convert(text)) {
    if (_fence.hasMatch(line)) inFence = !inFence;
    if (inFence) continue;
    final m = _heading.firstMatch(line);
    if (m != null) out.add(_norm(m[1]!));
  }
  return out;
}

String _norm(String heading) => heading
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

Future<void> _checkStalePaths(
  Workspace ws,
  GitRepositoryInterface git,
  List<String> issues,
) async {
  final tracked = (await git.listFiles(const [])).getOrElse((_) => const []);
  for (final f in tracked) {
    if (_staleExempt.contains(f) || !ws.exists(f)) continue;
    final String text;
    try {
      text = ws.read(f);
    } on Exception {
      continue; // binary
    }
    final lines = const LineSplitter().convert(text);
    final inVault = f.startsWith('$vaultRoot/');
    for (var i = 0; i < lines.length; i++) {
      if (_staleDocs.hasMatch(lines[i])) {
        issues.add(
          '$f:${i + 1}: "$_retiredDocs/" was retired; docs live under docs/',
        );
      }
      if (!inVault && _staleSpecs.hasMatch(lines[i])) {
        issues.add(
          '$f:${i + 1}: "$_retiredSpecs/" was retired; specs live under docs/specs/',
        );
      }
    }
  }
}
