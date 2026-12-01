import 'dart:io';

import 'package:path/path.dart' as p;

/// Every `.dart` file under `apps/*/lib` and `packages/*/lib` in [root], keyed
/// by root-relative path, except those [skip] rejects. Walks only each
/// package's `lib/`, never its `build/` or `.dart_tool/`.
Map<String, String> readLibSources(
  String root, {
  required bool Function(String rel) skip,
}) {
  final out = <String, String>{};
  for (final top in ['apps', 'packages']) {
    final dir = Directory(p.join(root, top));
    if (!dir.existsSync()) continue;
    for (final pkg in dir.listSync().whereType<Directory>()) {
      final lib = Directory(p.join(pkg.path, 'lib'));
      if (!lib.existsSync()) continue;
      for (final f in lib.listSync(recursive: true).whereType<File>()) {
        final rel = p.relative(f.path, from: root);
        if (!rel.endsWith('.dart') || skip(rel)) continue;
        out[rel] = f.readAsStringSync();
      }
    }
  }
  return out;
}
