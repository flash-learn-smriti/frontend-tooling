import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/milestone.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

String featureIssueBody(ScheduledFeature scheduled) =>
    '${scheduled.feature.brief.trim()}\n\n'
    '<!-- agentctl:estimate steps=${scheduled.feature.maxSteps} '
    'days=${scheduled.days} -->\n';

String _goal(String content) {
  final List<String> lines = content.split('\n');
  final int at = lines.indexWhere((String l) => l.trim() == '## Goal');
  if (at < 0) {
    return '';
  }
  final List<String> paragraph = <String>[];
  for (final String l in lines.skip(at + 1)) {
    if (l.trim().isEmpty) {
      if (paragraph.isEmpty) {
        continue;
      }
      break;
    }
    if (l.startsWith('#')) {
      break;
    }
    paragraph.add(l.trim());
  }
  return paragraph.join(' ');
}

bool _sameDay(DateTime? a, DateTime? b) => a == null || b == null
    ? a == b
    : a.year == b.year && a.month == b.month && a.day == b.day;

Future<GateResult> publishMilestone(
  Workspace ws,
  String slug, {
  required GitHubRepositoryInterface gh,
  required BoardRepositoryInterface? board,
  required AgentctlConfig config,
  required Repo repo,
  void Function(String line)? say,
}) async {
  final String notePath = '${HostProfile.current.milestonesDir}/$slug.md';
  final List<String> lines = <String>[];
  void report(String line) {
    lines.add(line);
    say?.call(line);
  }

  if (await repo.gitRepository.branch().orThrow() !=
      HostProfile.current.baseBranch) {
    throw GateError(
      'publish-milestone runs on ${HostProfile.current.baseBranch} in the main checkout; '
      'switch with: git switch ${HostProfile.current.baseBranch}',
    );
  }
  if (!ws.exists(notePath)) {
    throw GateError(
      '$notePath not found — write it with /agentctl:plan-milestone',
    );
  }
  final List<Change> pending = await repo.pending();
  final List<String> others = <String>[
    for (final Change c in pending)
      if (c.path != notePath) c.path,
  ];
  if (others.isNotEmpty) {
    throw GateError(
      'commit or stash these first; only $notePath may be uncommitted: '
      '${others.take(10).join(', ')}',
    );
  }

  final String content = ws.read(notePath);
  final MilestoneNote note = MilestoneNote.parse(notePath, content);
  final List<ScheduledFeature> scheduled = schedule(
    note,
    stepsPerDay: config.stepsPerDay,
  );
  await board?.ensureReady().orThrow();

  if (pending.isNotEmpty) {
    await repo.commit(
      subject: 'docs(milestone): $slug',
      trailers: <String, String>{'Topic': slug, 'Phase': 'milestone'},
      scope: CommitScope(allowed: (String path) => path == notePath),
    );
    try {
      await repo.push(HostProfile.current.baseBranch);
    } on GateError catch (e) {
      if (e.message.contains('rejected')) {
        throw GateError(
          '${e.message}\nPull first: git pull --rebase, then re-run',
        );
      }
      rethrow;
    }
    report('✔ committed and pushed $notePath');
  }

  final DateTime dueOn = scheduled.last.target;
  final String description = '${_goal(content)}\n\n$notePath';
  Milestone? milestone = await gh.findMilestone(note.title).orThrow();
  if (milestone == null) {
    milestone = await gh
        .createMilestone(note.title, description: description, dueOn: dueOn)
        .orThrow();
    report('✔ created milestone "${note.title}" due ${_date(dueOn)}');
  } else if (milestone.description != description ||
      !_sameDay(milestone.dueOn, dueOn)) {
    await gh
        .updateMilestone(
          milestone.number,
          description: description,
          dueOn: dueOn,
        )
        .orThrow();
    report('✔ updated milestone "${note.title}" due ${_date(dueOn)}');
  } else {
    report('• milestone "${note.title}" is up to date');
  }

  final List<Issue> inMilestone = await gh
      .milestoneIssues(note.title)
      .orThrow();
  final Map<String, int> numbers = <String, int>{};
  final Map<String, Object?> data = <String, Object?>{};
  for (final ScheduledFeature s in scheduled) {
    final MilestoneFeature f = s.feature;
    Issue? issue;
    String verb = 'reused';
    if (f.issue != null) {
      issue = await gh.issue(f.issue!).orThrow();
    } else {
      for (final Issue i in inMilestone) {
        if (i.title == f.title) {
          issue = i;
        }
      }
    }
    if (issue == null) {
      issue = await gh
          .createIssue(title: f.title, body: featureIssueBody(s))
          .orThrow();
      verb = 'created';
    }
    if (issue.milestone != note.title) {
      await gh.setMilestone(issue.number, milestone.number).orThrow();
      if (verb == 'reused') {
        verb = 'updated';
      }
    }
    numbers[f.topic] = issue.number;
    data['#${issue.number}'] = verb;
    report('${verb == 'reused' ? '•' : '✔'} $verb #${issue.number} ${f.title}');

    if (board != null) {
      if (await board.status(issue.number).orThrow() == null) {
        await board.setStatus(issue.number, BoardStatus.backlog).orThrow();
      }
      await board
          .setFields(
            issue.number,
            priority: f.priority,
            size: s.size,
            estimate: s.days,
            start: s.start,
            target: s.target,
          )
          .orThrow();
    }
  }

  for (final MilestoneFeature f in note.features) {
    final int feature = numbers[f.topic]!;
    final Set<int> have = <int>{
      for (final Issue i in await gh.blockedBy(feature).orThrow()) i.number,
    };
    for (final String d in f.dependsOn) {
      final int blocker = d.startsWith('#')
          ? int.parse(d.substring(1))
          : numbers[d]!;
      if (have.contains(blocker)) {
        continue;
      }
      await gh.addBlockedBy(feature, blocker).orThrow();
      report('✔ #$feature is blocked by #$blocker');
    }
  }

  final List<int> extras = <int>[
    for (final Issue i in inMilestone)
      if (!numbers.values.contains(i.number)) i.number,
  ];
  for (final int n in extras) {
    report('#$n is in the milestone but not in the note');
  }

  return GateResult(
    'publish-milestone',
    ok: true,
    summary: lines.join('\n'),
    data: <String, Object?>{
      'milestone': note.title,
      'issues': data,
      if (extras.isNotEmpty) 'not_in_note': extras,
    },
  );
}

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
