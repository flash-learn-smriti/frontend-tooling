import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/unified_diff.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:yaml/yaml.dart';

bool _inWorkspace(String path) => HostLayout.inMemberRoot(path);

/// The `removes:` allowances in a plan step's YAML frontmatter.
StepAllowances stepAllowances(
  String stepFileContent, {
  Map<String, List<String>> chainTests = const <String, List<String>>{},
}) {
  final List<String> lines = stepFileContent.split('\n');
  if (lines.isEmpty || lines.first.trim() != '---') {
    return const StepAllowances();
  }
  final int end = lines.indexWhere((String l) => l.trim() == '---', 1);
  if (end < 0) {
    return const StepAllowances();
  }
  final Object? doc;
  try {
    doc = loadYaml(lines.sublist(1, end).join('\n'));
  } on YamlException {
    return const StepAllowances();
  }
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
      if (tests is YamlList)
        for (final Object? e in tests)
          if (e is YamlMap && e['file'] != null) '${e['file']}',
    ],
    goldens: _strings(doc['goldens']),
    innerTests: <String, String>{
      if (tests is YamlList)
        for (final Object? e in tests)
          if (e is YamlMap &&
              e['file'] != null &&
              e['inner'] != null &&
              '${e['inner']}'.trim().isNotEmpty)
            '${e['file']}': '${e['inner']}',
    },
    doDeletes: <String>[
      for (final String bullet in _section(body, <String>{'Do'}))
        if (_deleteBullet.hasMatch(bullet)) ..._paths(bullet),
    ],
    dontPaths: <String>[
      for (final String bullet in _section(body, <String>{"Don't", 'Don’t'}))
        ..._paths(bullet),
    ],
  );
}

final RegExp _stepName = RegExp(r'^(\d\d)-(\d\d)-.*\.md$');

/// The `tests:` cases, by file, of every step in the same chain directory as
/// [stepPath] with a lower step number.
Map<String, List<String>> earlierChainTests(String root, String stepPath) {
  final RegExpMatch? own = _stepName.firstMatch(p.basename(stepPath));
  final Directory dir = Directory(p.join(root, p.dirname(stepPath)));
  if (own == null || !dir.existsSync()) {
    return const <String, List<String>>{};
  }
  final Map<String, List<String>> out = <String, List<String>>{};
  for (final FileSystemEntity e in dir.listSync()) {
    final RegExpMatch? m = _stepName.firstMatch(p.basename(e.path));
    if (e is! File || m == null || m[1] != own[1]) {
      continue;
    }
    if (int.parse(m[2]!) >= int.parse(own[2]!)) {
      continue;
    }
    final Object? doc = _frontmatter(e.readAsStringSync());
    final Object? tests = doc is YamlMap ? doc['tests'] : null;
    if (tests is! YamlList) {
      continue;
    }
    for (final Object? t in tests) {
      if (t is YamlMap && t['file'] != null) {
        (out['${t['file']}'] ??= <String>[]).addAll(_strings(t['cases']));
      }
    }
  }
  return out;
}

Object? _frontmatter(String content) {
  final List<String> lines = content.split('\n');
  if (lines.isEmpty || lines.first.trim() != '---') {
    return null;
  }
  final int end = lines.indexWhere((String l) => l.trim() == '---', 1);
  if (end < 0) {
    return null;
  }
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
      final int depth = head.group(1)!.length;
      if (level != null && depth <= level) {
        level = null;
      }
      if (level == null && titles.contains(head.group(2))) {
        level = depth;
      }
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

/// The change from [base] to the working tree under the host's member roots:
/// committed and uncommitted edits plus untracked files.
Future<ChangeSet> readChangeSet(
  String root,
  String base, {
  required ProcessRunner runner,
  String? stepPath,
}) async {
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
    if (!_inWorkspace(f.path)) {
      continue;
    }
    String? source;
    if (!f.created && !f.binary) {
      final ProcessOutput shown = await runner.run('git', <String>[
        'show',
        '$base:${f.oldPath ?? f.path}',
      ], workingDirectory: root);
      source = shown.exitCode == 0 ? shown.output : null;
    }
    files.add(
      FileChange(
        path: f.path,
        oldPath: f.oldPath,
        removed: f.removed,
        added: f.added,
        deleted: f.deleted,
        created: f.created,
        binary: f.binary,
        baseSource: source,
      ),
    );
  }
  final ProcessOutput others = await runner.run('git', <String>[
    'ls-files',
    '--others',
    '--exclude-standard',
  ], workingDirectory: root);
  for (final String path in others.output.split('\n')) {
    final File file = File(p.join(root, path));
    if (path.isEmpty || !_inWorkspace(path) || !file.existsSync()) {
      continue;
    }
    final List<String> text;
    try {
      text = file.readAsStringSync().split('\n');
    } on FileSystemException {
      files.add(FileChange(path: path, created: true, binary: true));
      continue;
    }
    if (text.isNotEmpty && text.last.isEmpty) {
      text.removeLast();
    }
    files.add(
      FileChange(
        path: path,
        created: true,
        added: <ChangedLine>[
          for (int i = 0; i < text.length; i++)
            ChangedLine(line: i + 1, text: text[i], hunk: 0),
        ],
      ),
    );
  }
  return ChangeSet(
    base: base,
    files: files,
    step: stepPath == null
        ? null
        : stepAllowances(
            File(p.join(root, stepPath)).readAsStringSync(),
            chainTests: earlierChainTests(root, stepPath),
          ),
  );
}
