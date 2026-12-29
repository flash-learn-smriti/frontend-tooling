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

// quality-ignore: computational-isolation — milestone sync interleaves each GitHub write with the read that follows it so issue numbers and board fields line up with the note order
// quality-ignore: dependency-fan-out — _MilestonePublish runs the milestone, issue, board and blocker syncs in sequence over one shared issue number map
// quality-ignore: parameter-count — publishMilestone is the command entry point and its GitHub port, board, config, repo and say hook are separate injected inputs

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

  final List<Change> pending = await _checkRunnable(ws, repo, notePath);
  final String content = ws.read(notePath);
  final (MilestoneNote note, List<ScheduledFeature> scheduled) = _scheduleNote(
    notePath,
    content,
    config.stepsPerDay,
  );
  await board?.ensureReady().orThrow();

  if (pending.isNotEmpty) {
    await _commitNote(repo, slug, notePath, report);
  }

  final _MilestonePublish run = _MilestonePublish(
    gh: gh,
    board: board,
    report: report,
    title: note.title,
  );
  final Milestone milestone = await run.syncMilestone(
    _milestoneDescription(content, notePath),
    scheduled.last.target,
  );
  final List<Issue> inMilestone = await gh
      .milestoneIssues(note.title)
      .orThrow();
  for (final ScheduledFeature s in scheduled) {
    await run.syncFeature(s, milestone, inMilestone);
  }
  await run.linkBlockers(note.features);

  final List<int> extras = run.extrasIn(inMilestone);
  for (final int n in extras) {
    report('#$n is in the milestone but not in the note');
  }
  return _publishResult(note.title, lines, run.data, extras);
}

String _milestoneDescription(String content, String notePath) =>
    '${_goal(content)}\n\n$notePath';

GateResult _publishResult(
  String title,
  List<String> lines,
  Map<String, Object?> issues,
  List<int> extras,
) => GateResult(
  'publish-milestone',
  ok: true,
  summary: lines.join('\n'),
  data: <String, Object?>{
    'milestone': title,
    'issues': issues,
    if (extras.isNotEmpty) 'not_in_note': extras,
  },
);

(MilestoneNote, List<ScheduledFeature>) _scheduleNote(
  String notePath,
  String content,
  int stepsPerDay,
) {
  final MilestoneNote note = MilestoneNote.parse(notePath, content);
  return (note, schedule(note, stepsPerDay: stepsPerDay));
}

Future<List<Change>> _checkRunnable(
  Workspace ws,
  Repo repo,
  String notePath,
) async {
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
  _rejectOtherChanges(pending, notePath);
  return pending;
}

void _rejectOtherChanges(List<Change> pending, String notePath) {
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
}

Future<void> _commitNote(
  Repo repo,
  String slug,
  String notePath,
  void Function(String line) report,
) async {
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

final class _MilestonePublish {
  _MilestonePublish({
    required this.gh,
    required this.board,
    required this.report,
    required this.title,
  });

  final GitHubRepositoryInterface gh;
  final BoardRepositoryInterface? board;
  final void Function(String line) report;
  final String title;
  final Map<String, int> numbers = <String, int>{};
  final Map<String, Object?> data = <String, Object?>{};

  Future<Milestone> syncMilestone(String description, DateTime dueOn) async {
    final Milestone? existing = await gh.findMilestone(title).orThrow();
    if (existing == null) {
      final Milestone created = await gh
          .createMilestone(title, description: description, dueOn: dueOn)
          .orThrow();
      report('✔ created milestone "$title" due ${_date(dueOn)}');
      return created;
    }
    if (existing.description != description ||
        !_sameDay(existing.dueOn, dueOn)) {
      await gh
          .updateMilestone(
            existing.number,
            description: description,
            dueOn: dueOn,
          )
          .orThrow();
      report('✔ updated milestone "$title" due ${_date(dueOn)}');
    } else {
      report('• milestone "$title" is up to date');
    }
    return existing;
  }

  Future<void> syncFeature(
    ScheduledFeature s,
    Milestone milestone,
    List<Issue> inMilestone,
  ) async {
    final MilestoneFeature f = s.feature;
    final Issue? found = await _findFeatureIssue(f, inMilestone);
    String verb = found == null ? 'created' : 'reused';
    final Issue issue =
        found ??
        await gh
            .createIssue(title: f.title, body: featureIssueBody(s))
            .orThrow();
    if (issue.milestone != title) {
      await gh.setMilestone(issue.number, milestone.number).orThrow();
      if (verb == 'reused') {
        verb = 'updated';
      }
    }
    numbers[f.topic] = issue.number;
    data['#${issue.number}'] = verb;
    report('${verb == 'reused' ? '•' : '✔'} $verb #${issue.number} ${f.title}');
    await _syncBoard(issue.number, s);
  }

  Future<Issue?> _findFeatureIssue(
    MilestoneFeature f,
    List<Issue> inMilestone,
  ) async {
    if (f.issue != null) {
      return gh.issue(f.issue!).orThrow();
    }
    Issue? found;
    for (final Issue i in inMilestone) {
      if (i.title == f.title) {
        found = i;
      }
    }
    return found;
  }

  Future<void> _syncBoard(int number, ScheduledFeature s) async {
    final BoardRepositoryInterface? b = board;
    if (b == null) {
      return;
    }
    if (await b.status(number).orThrow() == null) {
      await b.setStatus(number, BoardStatus.backlog).orThrow();
    }
    await b
        .setFields(
          number,
          priority: s.feature.priority,
          size: s.size,
          estimate: s.days,
          start: s.start,
          target: s.target,
        )
        .orThrow();
  }

  Future<void> linkBlockers(List<MilestoneFeature> features) async {
    for (final MilestoneFeature f in features) {
      final int feature = numbers[f.topic]!;
      final Set<int> have = <int>{
        for (final Issue i in await gh.blockedBy(feature).orThrow()) i.number,
      };
      for (final String d in f.dependsOn) {
        final int blocker = _blockerNumber(d);
        if (have.contains(blocker)) {
          continue;
        }
        await gh.addBlockedBy(feature, blocker).orThrow();
        report('✔ #$feature is blocked by #$blocker');
      }
    }
  }

  int _blockerNumber(String d) =>
      d.startsWith('#') ? int.parse(d.substring(1)) : numbers[d]!;

  List<int> extrasIn(List<Issue> inMilestone) => <int>[
    for (final Issue i in inMilestone)
      if (!numbers.values.contains(i.number)) i.number,
  ];
}

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
