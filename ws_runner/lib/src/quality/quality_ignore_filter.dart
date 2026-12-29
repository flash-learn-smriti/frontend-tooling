import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/quality_ignore.dart';
import 'package:ws_runner/src/quality/quality_rules.dart';

/// The findings left after the valid directives silenced theirs, with the
/// `quality-ignore` findings for bad and stale directives, and how many
/// findings were silenced.
class QualityIgnoreOutcome {
  const QualityIgnoreOutcome(this.findings, this.ignored);

  final List<QualityFinding> findings;
  final int ignored;
}

/// Applies the `quality-ignore` directives of the target files to
/// [context]'s findings. [completed] is the rules that ran to completion:
/// only their valid, non-evidence ignores that silence nothing are stale.
QualityIgnoreOutcome applyQualityIgnores(
  QualityContext context, {
  required Set<String> completed,
}) {
  final Map<String, List<String>> libraries = _libraryOwners(
    context,
    completed,
  );
  final Map<(String, String), QualityIgnore> valid =
      <(String, String), QualityIgnore>{};
  final List<QualityFinding> directives = <QualityFinding>[];
  for (final String path in _directiveFiles(context, libraries)) {
    final QualityIgnores parsed = parseQualityIgnores(
      context.unit(path),
      context.sources[path]!,
    );
    for (final QualityIgnore ignore in parsed.valid) {
      valid[(path, ignore.rule)] = ignore;
    }
    if (context.targets.contains(path)) {
      directives.addAll(_issueFindings(path, parsed.issues));
    }
  }
  final Set<(String, String)> used = <(String, String)>{};
  final List<QualityFinding> kept = <QualityFinding>[];
  int ignored = 0;
  for (final QualityFinding finding in context.findings) {
    final List<(String, String)> covering = <(String, String)>[
      for (final String owner in _owners(finding, libraries))
        if (valid.containsKey((owner, finding.rule))) (owner, finding.rule),
    ];
    if (covering.isEmpty) {
      kept.add(finding);
    } else {
      used.addAll(covering);
      ignored++;
    }
  }
  directives.addAll(_staleFindings(context, libraries, valid, used, completed));
  return QualityIgnoreOutcome(<QualityFinding>[
    ...kept,
    ...directives,
  ], ignored);
}

Map<String, List<String>> _libraryOwners(
  QualityContext context,
  Set<String> completed,
) =>
    context.findings.any(
          (QualityFinding f) => libraryQualityRules.contains(f.rule),
        ) ||
        completed.any(libraryQualityRules.contains)
    ? context.libraries
    : const <String, List<String>>{};

Iterable<String> _directiveFiles(
  QualityContext context,
  Map<String, List<String>> libraries,
) => <String>{...context.targets, ...libraries.keys}.where(
  (String path) => context.sources[path]?.contains(qualityIgnoreId) ?? false,
);

List<String> _owners(
  QualityFinding finding,
  Map<String, List<String>> libraries,
) => <String>[
  finding.path,
  if (libraryQualityRules.contains(finding.rule))
    for (final MapEntry<String, List<String>> library in libraries.entries)
      if (library.value.contains(finding.path)) library.key,
];

Iterable<QualityFinding> _issueFindings(
  String path,
  List<QualityIgnoreIssue> issues,
) => <QualityFinding>[
  for (final QualityIgnoreIssue issue in issues)
    QualityFinding(qualityIgnoreId, path, issue.line, issue.message),
];

Iterable<QualityFinding> _staleFindings(
  QualityContext context,
  Map<String, List<String>> libraries,
  Map<(String, String), QualityIgnore> valid,
  Set<(String, String)> used,
  Set<String> completed,
) => <QualityFinding>[
  for (final MapEntry<(String, String), QualityIgnore> entry in valid.entries)
    if (_isStale(context, libraries, entry.key, used, completed))
      QualityFinding(
        qualityIgnoreId,
        entry.key.$1,
        entry.value.line,
        'silences nothing: no ${entry.key.$2} finding in this file',
      ),
];

bool _isStale(
  QualityContext context,
  Map<String, List<String>> libraries,
  (String, String) key,
  Set<(String, String)> used,
  Set<String> completed,
) {
  final (String path, String rule) = key;
  return context.targets.contains(path) &&
      completed.contains(rule) &&
      !evidenceQualityRules.contains(rule) &&
      !used.contains(key) &&
      !_partOutsideScope(context, libraries[path], rule);
}

/// A library ignore may silence a finding in a part that is not a target, so
/// it is only judged when every part of its library is one.
bool _partOutsideScope(
  QualityContext context,
  List<String>? library,
  String rule,
) =>
    libraryQualityRules.contains(rule) &&
    (library ?? const <String>[])
        .skip(1)
        .any((String part) => !context.targets.contains(part));
