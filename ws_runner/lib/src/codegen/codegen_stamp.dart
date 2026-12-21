import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/workspace/workspace_member.dart';

/// SHA-256 over every codegen input and output (see the codegen stamp note).
String codegenStamp(
  String root,
  List<WorkspaceMember> members,
  String env, {
  String? envDir,
}) {
  final Set<String> files = <String>{};
  for (final WorkspaceMember m in members.where(
    (WorkspaceMember m) => m.hasBuildRunner,
  )) {
    final Directory dir = Directory(p.join(root, m.dir, 'lib'));
    if (dir.existsSync()) {
      for (final FileSystemEntity e in dir.listSync(
        recursive: true,
        followLinks: false,
      )) {
        if (e is File) {
          files.add(e.path);
        }
      }
    }
    for (final String n in <String>['build.yaml', 'pubspec.yaml']) {
      final File f = File(p.join(root, m.dir, n));
      if (f.existsSync()) {
        files.add(f.path);
      }
    }
  }
  for (final String f in <String>[
    p.join(root, 'pubspec.lock'),
    if (envDir != null) p.join(root, envDir, '.env.$env'),
  ]) {
    if (File(f).existsSync()) {
      files.add(f);
    }
  }
  final List<String> lines = <String>[
    for (final String f in files)
      '${p.posix.joinAll(p.split(p.relative(f, from: root)))}\x00${sha256.convert(File(f).readAsBytesSync())}',
  ]..sort();
  return sha256.convert(lines.join('\n').codeUnits).toString();
}
