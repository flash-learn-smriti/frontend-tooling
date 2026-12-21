library;

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec_docs.dart'
    show setFrontmatterValue;

Future<List<Issue>> openBlockers(
  GitHubRepositoryInterface gh,
  int issue,
) async => <Issue>[
  for (final Issue b in await gh.blockedBy(issue).orThrow())
    if (b.open) b,
];

Future<GateResult?> checkBlockers(
  GitHubRepositoryInterface gh,
  int issue, {
  required bool force,
}) async {
  if (force) {
    return null;
  }
  final List<Issue> open = await openBlockers(gh, issue);
  if (open.isEmpty) {
    return null;
  }
  return GateResult(
    'feature-start',
    ok: false,
    summary:
        'feature #$issue is blocked by open ${open.map((Issue b) => '#${b.number}').join(', ')} '
        '— finish them first or pass FORCE=1',
  );
}

class StartInfo {
  const StartInfo({
    this.milestone,
    this.milestoneUrl,
    this.brief = '',
    this.estimateSteps,
    this.estimateDays,
    this.forcedPast = const <int>[],
  });

  final String? milestone;
  final String? milestoneUrl;
  final String brief;
  final int? estimateSteps;
  final int? estimateDays;
  final List<int> forcedPast;
}

final RegExp _estimateMarker = RegExp(
  r'<!--\s*agentctl:estimate\s+([^>]*?)-->\n?',
);

Future<StartInfo> readStartInfo(
  GitHubRepositoryInterface gh,
  int issue, {
  List<int> forcedPast = const <int>[],
}) async {
  final Issue i = await gh.issue(issue).orThrow();
  final String? title = i.milestone;
  String? url;
  if (title != null) {
    final int? number =
        (await gh.findMilestone(title).orThrow())?.number ?? i.milestoneNumber;
    final String? repo = RegExp(r'^(.*)/issues/\d+$').firstMatch(i.url)?[1];
    if (number != null && repo != null) {
      url = '$repo/milestone/$number';
    }
  }
  final String marker = _estimateMarker.firstMatch(i.body)?[1] ?? '';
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

String applyStartInfo(String requirements, StartInfo info) {
  String out = requirements;

  if (info.brief.isNotEmpty) {
    out = out.replaceFirstMapped(
      RegExp(
        r'(^## Overview[ \t]*\n)(.*?)(?=^## |(?![\s\S]))',
        multiLine: true,
        dotAll: true,
      ),
      (Match m) {
        final List<String> comments = RegExp(
          '<!--.*?-->',
          dotAll: true,
        ).allMatches(m[2]!).map((RegExpMatch c) => c[0]!).toList();
        final String text = m[2]!.replaceAll(
          RegExp('<!--.*?-->', dotAll: true),
          '',
        );
        if (text.trim().isNotEmpty) {
          return m[0]!;
        }
        return '${m[1]}\n${comments.isEmpty ? '' : '${comments.join('\n')}\n\n'}'
            '${info.brief}\n\n';
      },
    );
  }

  out = out.replaceAll(
    RegExp(r'^\|\s*\*\*Forced start\*\*.*\r?\n', multiLine: true),
    '',
  );
  final String? milestone = info.milestone;
  final String cell = milestone == null
      ? '—'
      : info.milestoneUrl == null
      ? milestone
      : '[$milestone](${info.milestoneUrl})';
  final String rows = <String>[
    '| **Milestone** | $cell |',
    if (info.forcedPast.isNotEmpty)
      '| **Forced start** | forced past ${info.forcedPast.map((int n) => '#$n').join(', ')} |',
  ].join('\n');
  final RegExp milestoneRow = RegExp(
    r'^\|\s*\*\*Milestone\*\*.*$',
    multiLine: true,
  );
  out = milestoneRow.hasMatch(out)
      ? out.replaceFirst(milestoneRow, rows)
      : out.replaceFirstMapped(
          RegExp(r'^\|\s*\*\*GitHub issue\*\*.*$', multiLine: true),
          (Match m) => '${m[0]}\n$rows',
        );

  if (info.estimateSteps != null) {
    out = setFrontmatterValue(out, 'estimate_steps', '${info.estimateSteps}');
  }
  if (info.estimateDays != null) {
    out = setFrontmatterValue(out, 'estimate_days', '${info.estimateDays}');
  }
  return out;
}

Future<void> startOnBoard(BoardRepositoryInterface? board, int issue) async {
  if (board == null) {
    return;
  }
  await board.ensureReady().orThrow();
  await board.setStatus(issue, BoardStatus.draft).orThrow();
}
