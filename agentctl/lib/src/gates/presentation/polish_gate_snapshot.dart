part of 'polish_gate.dart';

Map<String, Map<String, Object>> testSnapshot(Workspace ws, List<String> dirs) {
  final Map<String, Map<String, Object>> out = <String, Map<String, Object>>{};
  for (final String dir in dirs) {
    for (final String sub in testDirs) {
      final String test = ws.abs('$dir/$sub');
      if (ws.files.type(test) != EntryType.directory) {
        continue;
      }
      _snapshotTree(ws, test, out);
    }
  }
  return out;
}

void _snapshotTree(
  Workspace ws,
  String test,
  Map<String, Map<String, Object>> out,
) {
  for (final FileEntry f in ws.files.list(test, recursive: true).orThrow()) {
    if (!_isSnapshotFile(f)) {
      continue;
    }
    final String src = ws.files.read(f.path).orThrow();
    out[p
        .relative(f.path, from: ws.root)
        .replaceAll(r'\', '/')] = <String, Object>{
      'tests': testDeclarations(src),
      'assertions': assertionCount(src),
    };
  }
}

bool _isSnapshotFile(FileEntry f) =>
    f.type == EntryType.file &&
    f.path.endsWith('.dart') &&
    !isGenerated(f.path);

bool _allowsFile(Set<String> allowRemoved, String path) => allowRemoved.any(
  (String e) => e.endsWith('.dart') && (path == e || path.endsWith('/$e')),
);

bool _allowsTest(Set<String> allowRemoved, String declaration) {
  final String name = declaration.substring(declaration.indexOf(': ') + 2);
  return allowRemoved.contains(declaration) || allowRemoved.contains(name);
}

List<String> _testsOf(Map<String, Object?> entry) =>
    (entry['tests']! as List<Object?>).cast<String>();

List<String> _fileRegressions(
  String path,
  Map<String, Object?> a,
  Map<String, Object?> b,
  Set<String> allowRemoved,
  bool allowAdditions,
) {
  final List<String> out = <String>[];
  final bool fileAllowed = _allowsFile(allowRemoved, path);
  final List<String> ta = _testsOf(a);
  final List<String> tb = _testsOf(b);
  final List<String> removed = ta.where((String t) => !tb.contains(t)).toList();
  final List<String> excused = fileAllowed
      ? removed
      : removed.where((String t) => _allowsTest(allowRemoved, t)).toList();
  final List<String> unexcused = removed
      .where((String t) => !excused.contains(t))
      .toList();
  final List<String> added = tb.where((String t) => !ta.contains(t)).toList();
  if (unexcused.isNotEmpty) {
    out.add('$path: removed/renamed ${unexcused.join(', ')}');
  }
  if (added.isNotEmpty && !allowAdditions) {
    out.add('$path: added ${added.join(', ')}');
  }
  final int na = a['assertions']! as int;
  final int nb = b['assertions']! as int;
  if (nb < na && excused.isEmpty && !fileAllowed) {
    out.add('$path: assertions dropped $na → $nb');
  }
  return out;
}

List<String> snapshotRegressions(
  Map<String, Object?> before,
  Map<String, Object?> after, {
  bool allowAdditions = false,
  Set<String> allowRemoved = const <String>{},
}) {
  final List<String> out = <String>[];
  for (final MapEntry<String, Object?>(key: String path, value: Object? old)
      in before.entries) {
    final Object? now = after[path];
    if (now == null) {
      if (!_allowsFile(allowRemoved, path)) {
        out.add('$path was deleted');
      }
      continue;
    }
    out.addAll(
      _fileRegressions(
        path,
        old! as Map<String, Object?>,
        now as Map<String, Object?>,
        allowRemoved,
        allowAdditions,
      ),
    );
  }
  for (final String path in after.keys) {
    if (!before.containsKey(path) && !allowAdditions) {
      out.add('$path is a new test file');
    }
  }
  return out;
}
