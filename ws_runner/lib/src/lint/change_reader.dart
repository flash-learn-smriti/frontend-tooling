import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/removed_test_directive.dart';
import 'package:ws_runner/src/lint/unified_diff.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:ws_runner/src/workspace/host_files.dart';
import 'package:yaml/yaml.dart';

bool _inWorkspace(String path) => HostLayout.inMemberRoot(path);

/// The `removes:` allowances in a plan step's YAML frontmatter.
StepAllowances stepAllowances(
  String stepFileContent, {
  Map<String, List<String>> chainTests = const <String, List<String>>{},
}) {
  final List<String> lines = stepFileContent.split('\n');
  final int end = _frontmatterEnd(lines);
  final Object? doc = end < 0 ? null : _loadFrontmatter(lines, end);
  if (doc is! YamlMap) {
    return const StepAllowances();
  }
  final Object? removes = doc['removes'];
  final YamlMap removed = removes is YamlMap ? removes : YamlMap();
  final Object? tests = doc['tests'];
  final List<String> body = lines.sublist(end + 1);
  return StepAllowances(
    refactor: doc['tdd'] == 'refactor',
    chainTests: chainTests,
    tests: _strings(removed['tests']),
    ponytails: _strings(removed['ponytails']),
    files: _strings(doc['files']),
    removesFiles: _strings(removed['files']),
    testFiles: <String>[
      for (final YamlMap t in _testMaps(tests))
        if (t['file'] != null) '${t['file']}',
    ],
    goldens: _strings(doc['goldens']),
    innerTests: _innerTests(tests),
    doDeletes: _deletePaths(body),
    dontPaths: <String>[
      for (final String bullet in _section(body, <String>{"Don't", 'Don’t'}))
        ..._paths(bullet),
    ],
  );
}

final RegExp _stepName = RegExp(r'^(\d\d)-(\d\d)-.*\.md$');

/// The `tests:` cases, by file, of every step in the same chain directory as
/// [stepPath] with a lower step number.
Map<String, List<String>> earlierChainTests(
  String root,
  String stepPath, {
  HostFiles hostFiles = const IoHostFiles(),
}) {
  final RegExpMatch? own = _stepName.firstMatch(p.basename(stepPath));
  final Directory dir = hostFiles.directory(p.join(root, p.dirname(stepPath)));
  if (own == null || !dir.existsSync()) {
    return const <String, List<String>>{};
  }
  final Map<String, List<String>> out = <String, List<String>>{};
  for (final FileSystemEntity e in dir.listSync()) {
    if (e is File && _isEarlierSibling(e.path, own)) {
      _addChainTests(out, _frontmatter(e.readAsStringSync()));
    }
  }
  return out;
}

bool _isEarlierSibling(String path, RegExpMatch own) {
  final RegExpMatch? m = _stepName.firstMatch(p.basename(path));
  return m != null && m[1] == own[1] && int.parse(m[2]!) < int.parse(own[2]!);
}

void _addChainTests(Map<String, List<String>> out, Object? doc) {
  final Object? tests = doc is YamlMap ? doc['tests'] : null;
  for (final YamlMap t in _testMaps(tests)) {
    if (t['file'] != null) {
      (out['${t['file']}'] ??= <String>[]).addAll(_strings(t['cases']));
    }
  }
}

Object? _frontmatter(String content) {
  final List<String> lines = content.split('\n');
  final int end = _frontmatterEnd(lines);
  return end < 0 ? null : _loadFrontmatter(lines, end);
}

int _frontmatterEnd(List<String> lines) {
  if (lines.isEmpty || lines.first.trim() != '---') {
    return -1;
  }
  return lines.indexWhere((String l) => l.trim() == '---', 1);
}

Object? _loadFrontmatter(List<String> lines, int end) {
  try {
    return loadYaml(lines.sublist(1, end).join('\n'));
  } on YamlException {
    return null;
  }
}

final RegExp _heading = RegExp(r'^(#{1,6})\s+(.*?)\s*#*\s*$');
final RegExp _bullet = RegExp(r'^\s*[-*]\s+(.*)$');
final RegExp _deleteBullet = RegExp(
  r'^(?:\*\*)?(?:delete|remove|drop)\b',
  caseSensitive: false,
);
final RegExp _backticked = RegExp('`([^`]+)`');

List<String> _strings(Object? v) =>
    v is YamlList ? <String>[for (final Object? e in v) '$e'] : <String>[];

List<YamlMap> _testMaps(Object? tests) => tests is YamlList
    ? <YamlMap>[
        for (final Object? e in tests)
          if (e is YamlMap) e,
      ]
    : <YamlMap>[];

Map<String, String> _innerTests(Object? tests) => <String, String>{
  for (final YamlMap t in _testMaps(tests))
    if (t['file'] != null &&
        t['inner'] != null &&
        '${t['inner']}'.trim().isNotEmpty)
      '${t['file']}': '${t['inner']}',
};

List<String> _deletePaths(List<String> body) => <String>[
  for (final String bullet in _section(body, <String>{'Do'}))
    if (_deleteBullet.hasMatch(bullet)) ..._paths(bullet),
];

List<String> _paths(String bullet) => <String>[
  for (final RegExpMatch m in _backticked.allMatches(bullet))
    if (m.group(1)!.contains('/')) m.group(1)!,
];

List<String> _section(List<String> body, Set<String> titles) {
  final List<String> bullets = <String>[];
  int? level;
  for (final String line in body) {
    final RegExpMatch? head = _heading.firstMatch(line);
    if (head != null) {
      level = _nextLevel(level, head, titles);
      continue;
    }
    if (level != null) {
      final RegExpMatch? bullet = _bullet.firstMatch(line);
      if (bullet != null) {
        bullets.add(bullet.group(1)!);
      }
    }
  }
  return bullets;
}

int? _nextLevel(int? level, RegExpMatch head, Set<String> titles) {
  final int depth = head.group(1)!.length;
  final bool closes = level != null && depth <= level;
  final int? open = closes ? null : level;
  final bool opens = open == null && titles.contains(head.group(2));
  return opens ? depth : open;
}

/// The change from [base] to the working tree under the host's member roots:
/// committed and uncommitted edits plus untracked files.
Future<ChangeSet> readChangeSet(
  String root,
  String base, {
  required ProcessRunner runner,
  String? stepPath,
  HostFiles hostFiles = const IoHostFiles(),
}) async {
  final List<FileChange> files = await _committedChanges(root, base, runner);
  files.addAll(await _untrackedChanges(root, runner, hostFiles));
  return ChangeSet(
    base: base,
    files: <FileChange>[
      for (final FileChange file in files)
        _withDirectiveSource(root, file, hostFiles),
    ],
    step: stepPath == null
        ? null
        : stepAllowances(
            hostFiles.file(p.join(root, stepPath)).readAsStringSync(),
            chainTests: earlierChainTests(root, stepPath, hostFiles: hostFiles),
          ),
  );
}

FileChange _withDirectiveSource(
  String root,
  FileChange f,
  HostFiles hostFiles,
) {
  if (f.deleted ||
      !isTestFile(f.path) ||
      !f.added.any((ChangedLine line) => removedTestName(line.text) != null)) {
    return f;
  }
  final File file = hostFiles.file(p.join(root, f.path));
  if (!file.existsSync()) {
    return f;
  }
  return FileChange(
    path: f.path,
    oldPath: f.oldPath,
    removed: f.removed,
    added: f.added,
    deleted: f.deleted,
    created: f.created,
    binary: f.binary,
    baseSource: f.baseSource,
    headSource: file.readAsStringSync(),
  );
}

Future<List<FileChange>> _committedChanges(
  String root,
  String base,
  ProcessRunner runner,
) async {
  final ProcessOutput diff = await runner.run('git', <String>[
    'diff',
    '-M',
    '--no-color',
    '--no-ext-diff',
    '--src-prefix=a/',
    '--dst-prefix=b/',
    '--unified=0',
    base,
  ], workingDirectory: root);
  final List<FileChange> files = <FileChange>[];
  for (final FileChange f in parseUnifiedDiff(diff.output)) {
    if (_inWorkspace(f.path)) {
      files.add(await _withBaseSource(root, base, f, runner));
    }
  }
  return files;
}

Future<FileChange> _withBaseSource(
  String root,
  String base,
  FileChange f,
  ProcessRunner runner,
) async {
  String? source;
  if (!f.created && !f.binary) {
    source = await _baseSource(root, base, f.oldPath ?? f.path, runner);
  }
  return FileChange(
    path: f.path,
    oldPath: f.oldPath,
    removed: f.removed,
    added: f.added,
    deleted: f.deleted,
    created: f.created,
    binary: f.binary,
    baseSource: source,
  );
}

Future<String?> _baseSource(
  String root,
  String base,
  String path,
  ProcessRunner runner,
) async {
  final ProcessOutput shown = await runner.run('git', <String>[
    'show',
    '$base:$path',
  ], workingDirectory: root);
  return shown.exitCode == 0 ? shown.output : null;
}

Future<List<FileChange>> _untrackedChanges(
  String root,
  ProcessRunner runner,
  HostFiles hostFiles,
) async {
  final ProcessOutput others = await runner.run('git', <String>[
    'ls-files',
    '--others',
    '--exclude-standard',
  ], workingDirectory: root);
  final List<FileChange> files = <FileChange>[];
  for (final String path in others.output.split('\n')) {
    final FileChange? change = _untrackedChange(root, path, hostFiles);
    if (change != null) {
      files.add(change);
    }
  }
  return files;
}

FileChange? _untrackedChange(String root, String path, HostFiles hostFiles) {
  final File file = hostFiles.file(p.join(root, path));
  if (path.isEmpty || !_inWorkspace(path) || !file.existsSync()) {
    return null;
  }
  final List<String> text;
  try {
    text = file.readAsStringSync().split('\n');
  } on FileSystemException {
    return FileChange(path: path, created: true, binary: true);
  }
  if (text.isNotEmpty && text.last.isEmpty) {
    text.removeLast();
  }
  return FileChange(
    path: path,
    created: true,
    added: <ChangedLine>[
      for (int i = 0; i < text.length; i++)
        ChangedLine(line: i + 1, text: text[i], hunk: 0),
    ],
  );
}
