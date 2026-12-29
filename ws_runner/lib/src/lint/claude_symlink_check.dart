import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

const String claudeSymlinkRuleId = 'smriti/claude-symlink';

const String _guide = 'docs/guides/code_style.md#Custom lint rules';

/// `smriti/claude-symlink`: every `packages/*/CLAUDE.md` and `apps/*/CLAUDE.md`
/// that exists must be a symlink to its `AGENTS.md`. Reads the real
/// filesystem, so it is a check beside the engine rather than a `LintRule`.
List<LintViolation> claudeSymlinkViolations(
  String root, {
  HostFiles files = const IoHostFiles(),
}) {
  final List<LintViolation> found = <LintViolation>[];
  for (final String group in <String>['apps', 'packages']) {
    final Directory dir = files.directory(p.join(root, group));
    if (!dir.existsSync()) {
      continue;
    }
    final List<Directory> members =
        dir.listSync(followLinks: false).whereType<Directory>().toList()
          ..sort((Directory a, Directory b) => a.path.compareTo(b.path));
    for (final Directory member in members) {
      final String path = p.join(member.path, 'CLAUDE.md');
      if (FileSystemEntity.typeSync(path, followLinks: false) ==
          FileSystemEntityType.notFound) {
        continue;
      }
      final bool linked =
          FileSystemEntity.typeSync(path, followLinks: false) ==
              FileSystemEntityType.link &&
          Link(path).targetSync() == 'AGENTS.md';
      if (!linked) {
        found.add(
          LintViolation(
            rule: claudeSymlinkRuleId,
            path: p.posix.join(group, p.basename(member.path), 'CLAUDE.md'),
            line: 1,
            message:
                'CLAUDE.md must be a symlink to AGENTS.md '
                '(ln -s AGENTS.md CLAUDE.md)',
            guide: _guide,
          ),
        );
      }
    }
  }
  return found;
}
