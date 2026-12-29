import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/agents/barrel_symbols.dart';
import 'package:ws_runner/src/agents/generated_blocks.dart';
import 'package:ws_runner/src/agents/map_block.dart';
import 'package:ws_runner/src/agents/widget_index.dart';
import 'package:ws_runner/src/host/host_config.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:ws_runner/src/workspace/load_workspace.dart';
import 'package:ws_runner/src/workspace/workspace_member.dart';

// quality-ignore: parameter-count — check, files and host are this command's CLI options, out and hostFiles are injected collaborators

// ponytail: only members under the configured packages_dir have generated blocks.
Future<int> runAgentsSync(
  String root, {
  required StringSink out,
  bool check = false,
  List<String> files = const <String>[],
  HostConfig? host,
  HostFiles hostFiles = const IoHostFiles(),
}) async {
  final AgentsSyncConfig? config =
      (host ?? HostConfig.load(root, files: hostFiles)).agentsSync;
  if (config == null) {
    out.writeln('agents-sync needs `agents_sync:` in $hostConfigFile');
    return 1;
  }
  final List<WorkspaceMember> members = loadWorkspace(root, files: hostFiles);
  final List<WorkspaceMember> scoped = _scoped(
    root,
    members,
    config,
    hostFiles,
    files,
  );
  final Map<String, String> sources = _readSources(
    root,
    members,
    config,
    hostFiles,
  );
  final List<_Result> results = <_Result>[
    for (final WorkspaceMember m in scoped)
      _packageResult(root, m, sources, config, hostFiles),
  ];

  final List<_Result> failed = _failed(results);
  if (failed.isNotEmpty) {
    _printLines(out, _failureLines(failed));
    return 1;
  }

  final List<_Result> changed = _changed(results);
  _writeChanged(out, root, changed, check, hostFiles);
  if (check && changed.isNotEmpty) {
    out.writeln('run `just agents-sync`');
    return 1;
  }
  return 0;
}

List<WorkspaceMember> _scoped(
  String root,
  List<WorkspaceMember> members,
  AgentsSyncConfig config,
  HostFiles hostFiles,
  List<String> files,
) => members
    .where(
      (WorkspaceMember m) =>
          m.dir.startsWith(config.packagesDir) &&
          hostFiles.file(p.join(root, m.dir, 'AGENTS.md')).existsSync() &&
          _inScope(m.dir, files),
    )
    .toList();

List<_Result> _failed(List<_Result> results) =>
    results.where((_Result r) => r.error != null).toList();

List<_Result> _changed(List<_Result> results) =>
    results.where((_Result r) => r.text != r.original).toList();

List<String> _failureLines(List<_Result> failed) => <String>[
  for (final _Result r in failed) '${r.path}: ${r.error}',
];

void _printLines(StringSink out, List<String> lines) {
  for (final String line in lines) {
    out.writeln(line);
  }
}

void _writeChanged(
  StringSink out,
  String root,
  List<_Result> changed,
  bool check,
  HostFiles hostFiles,
) {
  for (final _Result r in changed) {
    if (!check) {
      hostFiles.file(p.join(root, r.path)).writeAsStringSync(r.text!);
    }
    out.writeln(r.path);
  }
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

Map<String, String> _readSources(
  String root,
  List<WorkspaceMember> members,
  AgentsSyncConfig config,
  HostFiles hostFiles,
) => <String, String>{
  for (final MapEntry<String, File> e in _sourceFiles(
    root,
    members,
    config,
    hostFiles,
  ).entries)
    e.key: e.value.readAsStringSync(),
};

Map<String, File> _sourceFiles(
  String root,
  List<WorkspaceMember> members,
  AgentsSyncConfig config,
  HostFiles hostFiles,
) {
  final Map<String, File> out = <String, File>{};
  for (final WorkspaceMember m in members) {
    out['${m.dir}/pubspec.yaml'] = hostFiles.file(
      p.join(root, m.dir, 'pubspec.yaml'),
    );
    if (!m.dir.startsWith(config.packagesDir)) {
      continue;
    }
    final Directory lib = hostFiles.directory(p.join(root, m.dir, 'lib'));
    if (!lib.existsSync()) {
      continue;
    }
    for (final FileSystemEntity e in lib.listSync(recursive: true)) {
      if (e is File && e.path.endsWith('.dart')) {
        final String rel = p.relative(e.path, from: root).replaceAll(r'\', '/');
        out[rel] = e;
      }
    }
  }
  return out;
}

_Result _packageResult(
  String root,
  WorkspaceMember m,
  Map<String, String> sources,
  AgentsSyncConfig config,
  HostFiles hostFiles,
) {
  final String path = '${m.dir}/AGENTS.md';
  final String original = hostFiles.file(p.join(root, path)).readAsStringSync();
  final List<String> previousMap =
      generatedBlockLines(original, 'map') ?? <String>[];
  try {
    final String text = replaceGeneratedBlocks(original, <String, List<String>>{
      'barrel': barrelLines(m.dir, sources),
      'deps': <String>[depsLine(m.dir, sources)],
      'map': mapLines(m.dir, sources, previousMap),
      if (m.dir == config.designDir) 'widgets': widgetIndexLines(sources),
    });
    return _Result(path, original: original, text: text);
  } on FormatException catch (e) {
    return _Result(path, error: e.message);
  }
}
