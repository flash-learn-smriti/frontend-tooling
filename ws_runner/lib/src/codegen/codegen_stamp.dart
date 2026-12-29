import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

/// SHA-256 over every codegen input and output (see the codegen stamp note).
String codegenStamp(
  String root,
  List<WorkspaceMember> members,
  String env, {
  HostFiles hostFiles = const IoHostFiles(),
}) {
  final Map<String, List<int>> contents = <String, List<int>>{
    for (final String f in _inputPaths(root, members, hostFiles))
      p.posix.joinAll(p.split(p.relative(f, from: root))): hostFiles
          .file(f)
          .readAsBytesSync(),
  };
  return _digest(contents);
}

Set<String> _inputPaths(
  String root,
  List<WorkspaceMember> members,
  HostFiles hostFiles,
) {
  final Set<String> files = <String>{};
  for (final WorkspaceMember m in members) {
    if (m.hasBuildRunner) {
      files.addAll(_memberInputs(root, m, hostFiles));
    }
  }
  final String lock = p.join(root, 'pubspec.lock');
  if (hostFiles.file(lock).existsSync()) {
    files.add(lock);
  }
  return files;
}

String _digest(Map<String, List<int>> contents) {
  final List<String> lines = <String>[
    for (final MapEntry<String, List<int>> e in contents.entries)
      '${e.key}\x00${sha256.convert(e.value)}',
  ]..sort();
  return sha256.convert(lines.join('\n').codeUnits).toString();
}

Set<String> _memberInputs(String root, WorkspaceMember m, HostFiles hostFiles) {
  final Set<String> files = <String>{};
  final Directory dir = hostFiles.directory(p.join(root, m.dir, 'lib'));
  if (dir.existsSync()) {
    files.addAll(_filesUnder(dir));
  }
  for (final String n in <String>['build.yaml', 'pubspec.yaml']) {
    final File f = hostFiles.file(p.join(root, m.dir, n));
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
