import 'package:path/path.dart' as p;

/// Whether `files:` ([files]) covers a change to [path]: listed, or a
/// `barrel.dart` in the directory of a listed file.
bool coveredByFiles(List<String> files, String path) =>
    files.contains(path) ||
    (p.posix.basename(path) == 'barrel.dart' &&
        files.any((f) => p.posix.dirname(f) == p.posix.dirname(path)));

/// The files the `part` directives of [library], the source of the
/// library at [path], name, as workspace paths.
List<String> partsOf(String path, String library) => [
  for (final m in _part.allMatches(library))
    if (!m.group(2)!.contains(':')) _resolve(path, m.group(2)!),
];

/// [library] without the `part` directives that name a file of [files].
String withoutListedParts(String path, String library, List<String> files) =>
    library.replaceAllMapped(
      _part,
      (m) =>
          !m.group(2)!.contains(':') &&
              files.contains(_resolve(path, m.group(2)!))
          ? ''
          : m.group(0)!,
    );

final _part = RegExp(
  r'''^[ \t]*part\s+(['"])([^'"]*)\1\s*;''',
  multiLine: true,
);

String _resolve(String path, String uri) =>
    p.posix.normalize(p.posix.join(p.posix.dirname(path), uri));
