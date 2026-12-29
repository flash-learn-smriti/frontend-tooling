import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

@immutable
final class ExistingTestHit {
  const ExistingTestHit({
    required this.file,
    required this.line,
    required this.symbol,
  });

  final String file;
  final int line;
  final String symbol;

  @override
  bool operator ==(Object other) =>
      other is ExistingTestHit &&
      other.file == file &&
      other.line == line &&
      other.symbol == symbol;

  @override
  int get hashCode => Object.hash(file, line, symbol);
}

const List<String> _testRoots = <String>['test', 'integration_test'];

final class _Member {
  const _Member(this.dir, this.name, this.dependencies);

  final String dir;
  final String name;
  final Set<String> dependencies;
}

List<String> testScopeDirs(
  Workspace ws,
  String packageName, {
  bool transitive = false,
}) {
  final String? own = ws.packageDir(packageName);
  final List<String> dirs = <String>[?own];
  final List<_Member> members = _members(ws);
  final Set<String> seen = <String>{packageName};
  Set<String> frontier = <String>{packageName};
  while (frontier.isNotEmpty) {
    final List<_Member> found = <_Member>[
      for (final _Member m in members)
        if (!seen.contains(m.name) && m.dependencies.any(frontier.contains)) m,
    ];
    dirs.addAll(found.map((_Member m) => m.dir));
    seen.addAll(found.map((_Member m) => m.name));
    frontier = <String>{for (final _Member m in found) m.name};
    if (!transitive) {
      break;
    }
  }
  return dirs;
}

List<String> stepTestScopeDirs(Workspace ws, Iterable<String> packages) =>
    <String>{
      for (final String name in packages)
        ...testScopeDirs(ws, name, transitive: true),
    }.toList();

List<(String, RegExp)> _matchersFor(Iterable<String> symbols) =>
    <(String, RegExp)>[
      for (final String symbol in symbols.toSet())
        (symbol, RegExp(r'\b' + RegExp.escape(symbol) + r'\b')),
    ];

String? _readText(Workspace ws, String file) =>
    ws.files.read(ws.abs(file)).fold<String?>((_) => null, (String t) => t);

List<ExistingTestHit> existingTestHits(
  Workspace ws,
  Iterable<String> packageDirs,
  Iterable<String> symbols,
) {
  final List<(String, RegExp)> matchers = _matchersFor(symbols);
  if (matchers.isEmpty) {
    return <ExistingTestHit>[];
  }
  final List<ExistingTestHit> hits = <ExistingTestHit>[];
  for (final String file in testFilesIn(ws, packageDirs)) {
    final String? text = _readText(ws, file);
    if (text == null) {
      continue;
    }
    hits.addAll(_fileHits(file, text, matchers));
  }
  return hits;
}

List<ExistingTestHit> _fileHits(
  String file,
  String text,
  List<(String, RegExp)> matchers,
) {
  final List<ExistingTestHit> hits = <ExistingTestHit>[];
  final List<String> lines = text.split('\n');
  for (int i = 0; i < lines.length; i++) {
    for (final (String, RegExp) matcher in matchers) {
      if (matcher.$2.hasMatch(lines[i])) {
        hits.add(ExistingTestHit(file: file, line: i + 1, symbol: matcher.$1));
      }
    }
  }
  return hits;
}

List<_Member> _members(Workspace ws) {
  final List<_Member> out = <_Member>[];
  for (final String dir in ws.members()) {
    final String pubspec = p.posix.join(dir, 'pubspec.yaml');
    if (!ws.exists(pubspec)) {
      continue;
    }
    final Object? yaml = _load(ws.read(pubspec));
    if (yaml is! YamlMap || yaml['name'] is! String) {
      continue;
    }
    out.add(
      _Member(dir, yaml['name']! as String, <String>{
        ..._keys(yaml['dependencies']),
        ..._keys(yaml['dev_dependencies']),
      }),
    );
  }
  return out;
}

Object? _load(String text) {
  try {
    return loadYaml(text);
  } on YamlException {
    return null;
  }
}

Iterable<String> _keys(Object? section) => section is YamlMap
    ? section.keys.map((Object? key) => '$key')
    : const <String>[];

List<String> testFilesIn(Workspace ws, Iterable<String> packageDirs) {
  final Set<String> out = <String>{};
  for (final String dir in packageDirs.toSet()) {
    for (final String root in _testRoots) {
      out.addAll(_dartFilesUnder(ws, p.posix.join(dir, root)));
    }
  }
  return out.toList()..sort();
}

Iterable<String> _dartFilesUnder(Workspace ws, String root) {
  final List<FileEntry> entries = ws.files
      .list(ws.abs(root), recursive: true)
      .fold<List<FileEntry>>(
        (_) => const <FileEntry>[],
        (List<FileEntry> e) => e,
      );
  return <String>[
    for (final FileEntry entry in entries)
      if (entry.type == EntryType.file && entry.path.endsWith('.dart'))
        p.posix.joinAll(p.split(p.relative(entry.path, from: ws.root))),
  ];
}
