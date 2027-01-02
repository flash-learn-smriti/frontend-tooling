import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/change_rule.dart';
import 'package:ws_runner/src/lint/change_set.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';

RegExp get _libFile => HostLayout.anyMember('lib/');
final RegExp _versionLine = RegExp('^version:[ \t]*[^ \t]');
final RegExp _baseVersion = RegExp('^version:', multiLine: true);

/// `smriti/version-bump`: a member whose `lib/` changed bumps its pubspec
/// version.
///
/// ponytail: skipped under `--step`, where the orchestrator writes the plan's
/// version.
class VersionBumpRule extends ChangeRule {
  const VersionBumpRule()
    : super(
        id: 'smriti/version-bump',
        guide: 'docs/guides/code_style.md#Versioning',
        covers: const <String>['smriti/version-bump', 'without a version bump'],
      );

  @override
  List<LintViolation> check(ChangeSet change) {
    if (change.step != null) {
      return const <LintViolation>[];
    }
    final Set<String> members = <String>{};
    for (final FileChange file in change.files) {
      for (final String? path in <String?>[file.path, file.oldPath]) {
        final RegExpMatch? match = path == null
            ? null
            : _libFile.firstMatch(path);
        if (match != null) {
          members.add(match.group(1)!);
        }
      }
    }
    final List<String> sorted = members.toList()..sort();
    return <LintViolation>[
      for (final String member in sorted)
        if (_needsBump(change, '$member/pubspec.yaml'))
          violation(
            '$member/pubspec.yaml',
            1,
            'lib/ changed without a version bump in this pubspec.yaml '
                '(patch for a fix, minor for a feature, major for a breaking '
                'change)',
          ),
    ];
  }

  bool _needsBump(ChangeSet change, String pubspec) {
    for (final FileChange file in change.files) {
      if (file.path != pubspec) {
        continue;
      }
      if (file.added.any((ChangedLine l) => _versionLine.hasMatch(l.text))) {
        return false;
      }
      final String? base = file.baseSource;
      if (base != null && !_baseVersion.hasMatch(base)) {
        return false;
      }
    }
    return true;
  }
}
