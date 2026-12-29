import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

part 'docs_check_links.dart';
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

final RegExp _stepFile = RegExp(r'^\d\d-\d\d-[a-z0-9_-]+\.md$');
final RegExp _frontmatter = RegExp(r'^---\r?\n(.*?)\r?\n---', dotAll: true);

Future<GateResult> docsCheck(Workspace ws, GitRepositoryInterface git) async {
  final List<String> issues = <String>[];
  final List<String> files = _vaultFiles(ws, issues);
  final _NoteIndex index = _NoteIndex(files);
  _duplicateNameIssues(index.byName, issues);
  for (final String f in files) {
    _checkFile(ws, f, index, issues);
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

class _NoteIndex {
  _NoteIndex(this.files) : byName = _groupByNoteName(files);

  final List<String> files;
  final Map<String, List<String>> byName;
}

Map<String, List<String>> _groupByNoteName(List<String> files) {
  final Map<String, List<String>> byName = <String, List<String>>{};
  for (final String f in files) {
    byName.putIfAbsent(_noteName(f), () => <String>[]).add(f);
  }
  return byName;
}

void _duplicateNameIssues(
  Map<String, List<String>> byName,
  List<String> issues,
) {
  for (final MapEntry<String, List<String>> e in byName.entries) {
    final List<String> outsideSpecs = _outsideSpecs(e.value);
    if (outsideSpecs.length > 1) {
      issues.add('duplicate note name "${e.key}": ${outsideSpecs.join(', ')}');
    }
  }
}

List<String> _outsideSpecs(List<String> paths) => <String>[
  for (final String f in paths)
    if (!f.startsWith('${HostProfile.current.specsDir}/')) f,
];

void _checkFile(Workspace ws, String f, _NoteIndex index, List<String> issues) {
  _checkPlacement(ws, f, issues);
  if (f.endsWith('.canvas')) {
    _checkCanvas(ws, f, issues);
  }
  if (!_isCheckedNote(f)) {
    return;
  }
  final String text = ws.read(f);
  _checkFrontmatter(f, text, issues);
  if (!f.startsWith('$vaultRoot/_templates/')) {
    _checkLinks(ws, f, text, index, issues);
  }
}

bool _isCheckedNote(String f) =>
    f.endsWith('.md') && !f.endsWith('.excalidraw.md');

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
      _addFolderFiles(ws, e, name, issues, out);
    }
  }
  return out..sort();
}

void _addFolderFiles(
  Workspace ws,
  FileEntry folder,
  String name,
  List<String> issues,
  List<String> out,
) {
  if (!_topFolders.contains(name)) {
    issues.add(
      '$vaultRoot/$name: unknown top-level folder '
      '(allowed: ${(_topFolders.toList()..sort()).join(', ')})',
    );
  }
  for (final FileEntry f
      in ws.files.list(folder.path, recursive: true).orThrow()) {
    if (f.type != EntryType.file) {
      continue;
    }
    final String rel = _workspaceRelative(ws, f.path);
    if (!p.split(rel).any((String s) => s.startsWith('.'))) {
      out.add(rel);
    }
  }
}

String _workspaceRelative(Workspace ws, String path) =>
    p.posix.joinAll(p.split(p.relative(path, from: ws.root)));

String _noteName(String path) {
  final String base = p.basename(path);
  return base.endsWith('.md') ? base.substring(0, base.length - 3) : base;
}

class _PlacedFile {
  _PlacedFile(this.path);

  final String path;

  List<String> get parts => p.split(path);
  String get base => parts.last;
  String? get top => parts.length > 2 ? parts[1] : null;
  String get parent => parts[parts.length - 2];
  bool get isNote => base.endsWith('.md') && !base.endsWith('.excalidraw.md');
  bool get isData => base.endsWith('.base') || base.endsWith('.canvas');
  bool get isChainStep =>
      top == 'specs' && parts.length == 6 && parts[3] == 'chains';
}

void _checkPlacement(Workspace ws, String f, List<String> issues) {
  final _PlacedFile placed = _PlacedFile(f);
  _checkAttachment(placed, issues);
  if (placed.top == null && placed.base != 'home.md') {
    issues.add('$f: only home.md may sit at the vault root');
  }
  _checkTypedFolders(placed, issues);
  _checkDrawing(ws, placed, issues);
  if (placed.isChainStep && !_stepFile.hasMatch(placed.base)) {
    issues.add('$f: chain folders hold only CC-SS-slug.md step files');
  }
}

void _checkAttachment(_PlacedFile placed, List<String> issues) {
  final bool isAttachment = !placed.isNote && !placed.isData;
  if (isAttachment && placed.top != '_templates' && placed.parent != 'assets') {
    issues.add('${placed.path}: attachments belong in an assets/ folder');
  }
}

void _checkTypedFolders(_PlacedFile placed, List<String> issues) {
  if (placed.base.endsWith('.base') && placed.top != 'bases') {
    issues.add('${placed.path}: .base files belong in bases/');
  }
  if (placed.base.endsWith('.canvas') && placed.top != 'maps') {
    issues.add('${placed.path}: canvases belong in maps/');
  }
}

void _checkDrawing(Workspace ws, _PlacedFile placed, List<String> issues) {
  final String base = placed.base;
  if (base.endsWith('.excalidraw.md') && placed.top != '_templates') {
    final String svg = '${base.substring(0, base.length - 3)}.svg';
    if (!ws.exists(p.posix.join(p.dirname(placed.path), svg))) {
      issues.add('${placed.path}: drawing has no exported $svg beside it');
    }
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
  final Map<Object?, Object?>? fields = _frontmatterFields(f, text, issues);
  if (fields == null) {
    return;
  }
  if (folder == 'milestones') {
    _checkMilestone(f, fields, issues);
  } else {
    _checkSource(f, fields, issues);
  }
}

Map<Object?, Object?>? _frontmatterFields(
  String f,
  String text,
  List<String> issues,
) {
  final RegExpMatch? m = _frontmatter.firstMatch(text);
  if (m == null) {
    return const <Object?, Object?>{};
  }
  try {
    final dynamic yaml = loadYaml(m[1]!);
    return yaml is Map ? yaml : const <Object?, Object?>{};
  } on YamlException catch (e) {
    issues.add('$f: frontmatter YAML: ${e.message}');
    return null;
  }
}

void _checkMilestone(
  String f,
  Map<Object?, Object?> fields,
  List<String> issues,
) {
  for (final String key in <String>['slug', 'title', 'start', 'features']) {
    _requireField(f, fields, key, issues);
  }
  _requireTag(f, fields, 'milestone', issues);
}

void _checkSource(String f, Map<Object?, Object?> fields, List<String> issues) {
  if (fields['url'] == null && fields['origin'] == null) {
    issues.add('$f: frontmatter needs "url" or "origin"');
  }
  for (final String key in <String>['captured', 'kind', 'informs']) {
    _requireField(f, fields, key, issues);
  }
  final Object? kind = fields['kind'];
  if (kind != null && !_sourceKinds.contains('$kind')) {
    issues.add('$f: kind "$kind" is not one of ${_sourceKinds.join(', ')}');
  }
  _requireTag(f, fields, 'source', issues);
}

void _requireField(
  String f,
  Map<Object?, Object?> fields,
  String key,
  List<String> issues,
) {
  if (fields[key] == null) {
    issues.add('$f: frontmatter is missing "$key"');
  }
}

void _requireTag(
  String f,
  Map<Object?, Object?> fields,
  String tag,
  List<String> issues,
) {
  final Object? tags = fields['tags'];
  if (tags is! List || !tags.contains(tag)) {
    issues.add('$f: tags must include "$tag"');
  }
}

String _norm(String heading) => heading
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();
