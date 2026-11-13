import '../../chain/domain/entities/agentctl_config.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../github/domain/entities/board_config.dart';
import '../../github/domain/entities/github_entities.dart';
import '../../github/domain/repositories/board_repository_interface.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../plan/domain/milestone.dart';
import '../../workspace/domain/repo.dart';
import '../../workspace/domain/workspace.dart';

const _devBranch = 'dev';

/// The issue body: the brief and the machine line `feature-start` reads back.
String featureIssueBody(ScheduledFeature scheduled) =>
    '${scheduled.feature.brief.trim()}\n\n'
    '<!-- agentctl:estimate steps=${scheduled.feature.maxSteps} '
    'days=${scheduled.days} -->\n';

/// The first paragraph under `## Goal`, on one line.
String _goal(String content) {
  final lines = content.split('\n');
  final at = lines.indexWhere((l) => l.trim() == '## Goal');
  if (at < 0) return '';
  final paragraph = <String>[];
  for (final l in lines.skip(at + 1)) {
    if (l.trim().isEmpty) {
      if (paragraph.isEmpty) continue;
      break;
    }
    if (l.startsWith('#')) break;
    paragraph.add(l.trim());
  }
  return paragraph.join(' ');
}

bool _sameDay(DateTime? a, DateTime? b) => a == null || b == null
    ? a == b
    : a.year == b.year && a.month == b.month && a.day == b.day;

/// Commits the milestone note to `dev`, then creates or updates the GitHub
/// milestone, its feature issues, their dependencies and their board cards.
/// Safe to re-run; it never closes, re-titles or re-statuses anything.
Future<GateResult> publishMilestone(
  Workspace ws,
  String slug, {
  required GitHubRepositoryInterface gh,
  required BoardRepositoryInterface? board,
  required AgentctlConfig config,
  required Repo repo,
  void Function(String line)? say,
}) async {
  final notePath = 'docs/milestones/$slug.md';
  final lines = <String>[];
  void report(String line) {
    lines.add(line);
    say?.call(line);
  }

  if (await repo.gitRepository.branch().orThrow() != _devBranch) {
    throw GateError(
      'publish-milestone runs on $_devBranch in the main checkout; '
      'switch with: git switch $_devBranch',
    );
  }
  if (!ws.exists(notePath)) {
    throw GateError('$notePath not found — write it with /plan-milestone');
  }
  final pending = await repo.pending();
  final others = [
    for (final c in pending)
      if (c.path != notePath) c.path,
  ];
  if (others.isNotEmpty) {
    throw GateError(
      'commit or stash these first; only $notePath may be uncommitted: '
      '${others.take(10).join(', ')}',
    );
  }

  final content = ws.read(notePath);
  final note = MilestoneNote.parse(notePath, content);
  final scheduled = schedule(note, stepsPerDay: config.stepsPerDay);
  await board?.ensureReady().orThrow();

  if (pending.isNotEmpty) {
    await repo.commit(
      subject: 'docs(milestone): $slug',
      trailers: {'Topic': slug, 'Phase': 'milestone'},
      scope: CommitScope(allowed: (path) => path == notePath),
    );
    try {
      await repo.push(_devBranch);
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

  final dueOn = scheduled.last.target;
  final description = '${_goal(content)}\n\n$notePath';
  var milestone = await gh.findMilestone(note.title).orThrow();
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

  final inMilestone = await gh.milestoneIssues(note.title).orThrow();
  final numbers = <String, int>{};
  final data = <String, Object?>{};
  for (final s in scheduled) {
    final f = s.feature;
    Issue? issue;
    var verb = 'reused';
    if (f.issue != null) {
      issue = await gh.issue(f.issue!).orThrow();
    } else {
      for (final i in inMilestone) {
        if (i.title == f.title) issue = i;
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
      if (verb == 'reused') verb = 'updated';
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

  for (final f in note.features) {
    final feature = numbers[f.topic]!;
    final have = {
      for (final i in await gh.blockedBy(feature).orThrow()) i.number,
    };
    for (final d in f.dependsOn) {
      final blocker = d.startsWith('#')
          ? int.parse(d.substring(1))
          : numbers[d]!;
      if (have.contains(blocker)) continue;
      await gh.addBlockedBy(feature, blocker).orThrow();
      report('✔ #$feature is blocked by #$blocker');
    }
  }

  final extras = [
    for (final i in inMilestone)
      if (!numbers.values.contains(i.number)) i.number,
  ];
  for (final n in extras) {
    report('#$n is in the milestone but not in the note');
  }

  return GateResult(
    'publish-milestone',
    ok: true,
    summary: lines.join('\n'),
    data: {
      'milestone': note.title,
      'issues': data,
      if (extras.isNotEmpty) 'not_in_note': extras,
    },
  );
}

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
