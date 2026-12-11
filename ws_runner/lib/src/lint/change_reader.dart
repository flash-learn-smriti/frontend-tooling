import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/unified_diff.dart';
import 'package:ws_runner/src/process/process_runner.dart';
import 'package:yaml/yaml.dart';

const List<String> _roots = <String>['apps/', 'packages/', 'tool/'];

bool _inWorkspace(String path) => _roots.any(path.startsWith);

/// The `removes:` allowances in a plan step's YAML frontmatter.
StepAllowances stepAllowances(String stepFileContent) {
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
    tests: _strings(removed['tests']),
    ponytails: _strings(removed['ponytails']),
    files: _strings(doc['files']),
    testFiles: <String>[
      if (tests is YamlList)
        for (final Object? e in tests)
          if (e is YamlMap && e['file'] != null) '${e['file']}',
    ],
    goldens: _strings(doc['goldens']),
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

/// The change from [base] to the working tree under `apps/`, `packages/` and
/// `tool/`: committed and uncommitted edits plus untracked files.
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
    if (!f.created) {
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
    final List<String> text = file.readAsStringSync().split('\n');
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
        : stepAllowances(File(p.join(root, stepPath)).readAsStringSync()),
  );
}
