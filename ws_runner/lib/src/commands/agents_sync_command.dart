import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/agents/barrel_symbols.dart';
import 'package:ws_runner/src/agents/generated_blocks.dart';
import 'package:ws_runner/src/agents/map_block.dart';
import 'package:ws_runner/src/agents/widget_index.dart';
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

const String _kPackages = 'packages/';
const String _kDesignDir = 'packages/design';

// ponytail: apps/ and tool/ have no generated blocks, only packages/ do.
Future<int> runAgentsSync(
  String root, {
  required StringSink out,
  bool check = false,
  List<String> files = const <String>[],
}) async {
  final List<WorkspaceMember> members = loadWorkspace(root);
  final List<WorkspaceMember> scoped = members
      .where(
        (WorkspaceMember m) =>
            m.dir.startsWith(_kPackages) &&
            File(p.join(root, m.dir, 'AGENTS.md')).existsSync() &&
            _inScope(m.dir, files),
      )
      .toList();
  final Map<String, String> sources = _readSources(root, members);
  final List<_Result> results = <_Result>[
    for (final WorkspaceMember m in scoped) _packageResult(root, m, sources),
  ];

  final List<_Result> failed = results
      .where((_Result r) => r.error != null)
      .toList();
  if (failed.isNotEmpty) {
    for (final _Result r in failed) {
      out.writeln('${r.path}: ${r.error}');
    }
    return 1;
  }

  final List<_Result> changed = results
      .where((_Result r) => r.text != r.original)
      .toList();
  for (final _Result r in changed) {
    if (!check) {
      File(p.join(root, r.path)).writeAsStringSync(r.text!);
    }
    out.writeln(r.path);
  }
  if (check && changed.isNotEmpty) {
    out.writeln('run `just agents-sync`');
    return 1;
  }
  return 0;
}

class _Result {
  const _Result(this.path, {this.original, this.text, this.error});

  final String path;
  final String? original;
  final String? text;
  final String? error;
}

bool _inScope(String dir, List<String> files) {
  if (files.isEmpty) {
    return true;
  }
  return files.any((String file) {
    final String norm = p.posix.normalize(file.replaceAll(r'\', '/'));
    return norm == dir || norm.startsWith('$dir/') || dir.startsWith('$norm/');
  });
}

Map<String, String> _readSources(String root, List<WorkspaceMember> members) {
  final Map<String, String> out = <String, String>{};
  for (final WorkspaceMember m in members) {
    out['${m.dir}/pubspec.yaml'] = File(p.join(root, m.dir, 'pubspec.yaml'))
        .readAsStringSync();
    if (!m.dir.startsWith(_kPackages)) {
      continue;
    }
    final Directory lib = Directory(p.join(root, m.dir, 'lib'));
    if (!lib.existsSync()) {
      continue;
    }
    for (final FileSystemEntity e in lib.listSync(recursive: true)) {
      if (e is File && e.path.endsWith('.dart')) {
        final String rel = p.relative(e.path, from: root).replaceAll(r'\', '/');
        out[rel] = e.readAsStringSync();
      }
    }
  }
  return out;
}

_Result _packageResult(
  String root,
  WorkspaceMember m,
  Map<String, String> sources,
) {
  final String path = '${m.dir}/AGENTS.md';
  final String original = File(p.join(root, path)).readAsStringSync();
  final List<String> previousMap =
      generatedBlockLines(original, 'map') ?? <String>[];
  try {
    final String text = replaceGeneratedBlocks(original, <String, List<String>>{
      'barrel': barrelLines(m.dir, sources),
      'deps': <String>[depsLine(m.dir, sources)],
      'map': mapLines(m.dir, sources, previousMap),
      if (m.dir == _kDesignDir) 'widgets': widgetIndexLines(sources),
    });
    return _Result(path, original: original, text: text);
  } on FormatException catch (e) {
    return _Result(path, error: e.message);
  }
}
