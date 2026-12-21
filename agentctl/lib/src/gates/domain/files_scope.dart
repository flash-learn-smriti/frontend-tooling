import 'package:path/path.dart' as p;

bool coveredByFiles(List<String> files, String path) =>
    files.contains(path) ||
    (p.posix.basename(path) == 'barrel.dart' &&
        files.any((String f) => p.posix.dirname(f) == p.posix.dirname(path)));

List<String> partsOf(String path, String library) => <String>[
  for (final RegExpMatch m in _part.allMatches(library))
    if (!m.group(2)!.contains(':')) _resolve(path, m.group(2)!),
];

String withoutListedParts(String path, String library, List<String> files) =>
    library.replaceAllMapped(
      _part,
      (Match m) =>
          !m.group(2)!.contains(':') &&
              files.contains(_resolve(path, m.group(2)!))
          ? ''
          : m.group(0)!,
    );

final RegExp _part = RegExp(
  r'''^[ \t]*part\s+(['"])([^'"]*)\1\s*;''',
  multiLine: true,
);

String _resolve(String path, String uri) =>
    p.posix.normalize(p.posix.join(p.posix.dirname(path), uri));
