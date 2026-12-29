import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/workspace/workspace_member.dart';

/// SHA-256 over every codegen input and output (see the codegen stamp note).
String codegenStamp(String root, List<WorkspaceMember> members, String env) {
  final Set<String> files = <String>{};
  for (final WorkspaceMember m in members) {
    if (m.hasBuildRunner) {
      files.addAll(_memberInputs(root, m));
    }
  }
  final String lock = p.join(root, 'pubspec.lock');
  if (File(lock).existsSync()) {
    files.add(lock);
  }
  final List<String> lines = <String>[
    for (final String f in files)
      '${p.posix.joinAll(p.split(p.relative(f, from: root)))}\x00${sha256.convert(File(f).readAsBytesSync())}',
  ]..sort();
  return sha256.convert(lines.join('\n').codeUnits).toString();
}

Set<String> _memberInputs(String root, WorkspaceMember m) {
  final Set<String> files = <String>{};
  final Directory dir = Directory(p.join(root, m.dir, 'lib'));
  if (dir.existsSync()) {
    files.addAll(_filesUnder(dir));
  }
  for (final String n in <String>['build.yaml', 'pubspec.yaml']) {
    final File f = File(p.join(root, m.dir, n));
    if (f.existsSync()) {
      files.add(f.path);
    }
  }
  return files;
}

Iterable<String> _filesUnder(Directory dir) => dir
    .listSync(recursive: true, followLinks: false)
    .whereType<File>()
    .map((File f) => f.path);
