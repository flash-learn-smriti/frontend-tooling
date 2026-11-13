/// What the feature lifecycle reads from and writes to GitHub around
/// `feature-start` and `publish-plan`: blockers, the issue's milestone and
/// brief, and the board card.
library;

import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../github/domain/entities/board_config.dart';
import '../../github/domain/entities/github_entities.dart';
import '../../github/domain/repositories/board_repository_interface.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../plan/domain/spec_docs.dart' show setFrontmatterValue;

/// The issues blocking [issue] that are still open.
Future<List<Issue>> openBlockers(
  GitHubRepositoryInterface gh,
  int issue,
) async => [
  for (final b in await gh.blockedBy(issue).orThrow())
    if (b.open) b,
];

/// Null when the start may go ahead; otherwise the refusal. With [force] never
/// refuses.
Future<GateResult?> checkBlockers(
  GitHubRepositoryInterface gh,
  int issue, {
  required bool force,
}) async {
  if (force) return null;
  final open = await openBlockers(gh, issue);
  if (open.isEmpty) return null;
  return GateResult(
    'feature-start',
    ok: false,
    summary:
        'feature #$issue is blocked by open ${open.map((b) => '#${b.number}').join(', ')} '
        '— finish them first or pass FORCE=1',
  );
}

/// What `feature-start` copies from the issue into requirements.md.
class StartInfo {
  const StartInfo({
    this.milestone,
    this.milestoneUrl,
    this.brief = '',
    this.estimateSteps,
    this.estimateDays,
    this.forcedPast = const [],
  });

  final String? milestone;
  final String? milestoneUrl;
  final String brief;
  final int? estimateSteps;
  final int? estimateDays;
  final List<int> forcedPast;
}

final _estimateMarker = RegExp(r'<!--\s*agentctl:estimate\s+([^>]*?)-->\n?');

/// The issue's milestone, brief and estimate: everything `feature-start` puts
/// into requirements.md.
Future<StartInfo> readStartInfo(
  GitHubRepositoryInterface gh,
  int issue, {
  List<int> forcedPast = const [],
}) async {
  final i = await gh.issue(issue).orThrow();
  final title = i.milestone;
  String? url;
  if (title != null) {
    final number =
        (await gh.findMilestone(title).orThrow())?.number ?? i.milestoneNumber;
    final repo = RegExp(r'^(.*)/issues/\d+$').firstMatch(i.url)?[1];
    if (number != null && repo != null) url = '$repo/milestone/$number';
  }
  final marker = _estimateMarker.firstMatch(i.body)?[1] ?? '';
  int? number(String key) =>
      int.tryParse(RegExp('$key=(\\d+)').firstMatch(marker)?[1] ?? '');
  return StartInfo(
    milestone: title,
    milestoneUrl: url,
    brief: i.body.replaceAll(_estimateMarker, '').trim(),
    estimateSteps: number('steps'),
    estimateDays: number('days'),
    forcedPast: forcedPast,
  );
}

/// Fills the Overview (only while it is still the template comment), the
/// Milestone and Forced start rows, and the estimate frontmatter.
String applyStartInfo(String requirements, StartInfo info) {
  var out = requirements;

  if (info.brief.isNotEmpty) {
    out = out.replaceFirstMapped(
      RegExp(
        r'(^## Overview[ \t]*\n)(.*?)(?=^## |(?![\s\S]))',
        multiLine: true,
        dotAll: true,
      ),
      (m) {
        final comments = RegExp(
          r'<!--.*?-->',
          dotAll: true,
        ).allMatches(m[2]!).map((c) => c[0]!).toList();
        final text = m[2]!.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
        if (text.trim().isNotEmpty) return m[0]!;
        return '${m[1]}\n${comments.isEmpty ? '' : '${comments.join('\n')}\n\n'}'
            '${info.brief}\n\n';
      },
    );
  }

  out = out.replaceAll(
    RegExp(r'^\|\s*\*\*Forced start\*\*.*\r?\n', multiLine: true),
    '',
  );
  final milestone = info.milestone;
  final cell = milestone == null
      ? '—'
      : info.milestoneUrl == null
      ? milestone
      : '[$milestone](${info.milestoneUrl})';
  final rows = [
    '| **Milestone** | $cell |',
    if (info.forcedPast.isNotEmpty)
      '| **Forced start** | forced past '
          '${info.forcedPast.map((n) => '#$n').join(', ')} |',
  ].join('\n');
  final milestoneRow = RegExp(r'^\|\s*\*\*Milestone\*\*.*$', multiLine: true);
  out = milestoneRow.hasMatch(out)
      ? out.replaceFirst(milestoneRow, rows)
      : out.replaceFirstMapped(
          RegExp(r'^\|\s*\*\*GitHub issue\*\*.*$', multiLine: true),
          (m) => '${m[0]}\n$rows',
        );

  if (info.estimateSteps != null) {
    out = setFrontmatterValue(out, 'estimate_steps', '${info.estimateSteps}');
  }
  if (info.estimateDays != null) {
    out = setFrontmatterValue(out, 'estimate_days', '${info.estimateDays}');
  }
  return out;
}

/// The feature's card shows Draft; a no-op without a board.
Future<void> startOnBoard(BoardRepositoryInterface? board, int issue) async {
  if (board == null) return;
  await board.ensureReady().orThrow();
  await board.setStatus(issue, BoardStatus.draft).orThrow();
}
