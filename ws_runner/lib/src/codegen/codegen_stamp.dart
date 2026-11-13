import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../workspace/workspace_member.dart';

/// SHA-256 over every codegen input and output (see the codegen stamp note).
String codegenStamp(String root, List<WorkspaceMember> members, String env) {
  final files = <String>{};
  for (final m in members.where((m) => m.hasBuildRunner)) {
    final dir = Directory(p.join(root, m.dir, 'lib'));
    if (dir.existsSync()) {
      for (final e in dir.listSync(recursive: true, followLinks: false)) {
        if (e is File) files.add(e.path);
      }
    }
    for (final n in ['build.yaml', 'pubspec.yaml']) {
      final f = File(p.join(root, m.dir, n));
      if (f.existsSync()) files.add(f.path);
    }
  }
  for (final f in [
    p.join(root, 'pubspec.lock'),
    p.join(root, 'packages', 'core', 'env', '.env.$env'),
  ]) {
    if (File(f).existsSync()) files.add(f);
  }
  final lines = [
    for (final f in files)
      '${p.posix.joinAll(p.split(p.relative(f, from: root)))}\x00'
          '${sha256.convert(File(f).readAsBytesSync())}',
  ]..sort();
  return sha256.convert(lines.join('\n').codeUnits).toString();
}
