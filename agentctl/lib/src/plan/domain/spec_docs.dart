import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

// quality-ignore: parameter-count — progress takes the git port and two optional filters, which are independent options of one command entry point.

String get templatePath => HostProfile.current.specTemplate;

String isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String titleOf(String name) {
  final Iterable<String> words = name
      .split(RegExp('[_-]+'))
      .where((String w) => w.isNotEmpty);
  final String text = words.join(' ');
  return text.isEmpty ? name : text[0].toUpperCase() + text.substring(1);
}

String? issueUrl(String remote, String number) {
  final RegExpMatch? m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
      .firstMatch(remote.trim());
  return m == null ? null : 'https://github.com/${m[1]}/${m[2]}/issues/$number';
}

String renderTemplate(String template, Map<String, String> values) =>
    template.replaceAllMapped(
      RegExp(r'\{\{(\w+)\}\}'),
      (Match m) => values[m[1]] ?? m[0]!,
    );

Future<GateResult> newSpec(
  Workspace ws,
  GitRepositoryInterface git,
  String name,
  String? issue,
  DateTime now,
) async {
  if (!RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(name)) {
    throw GateError('NAME must be snake_case, e.g. browse_page');
  }
  if (<String>{
    'main',
    HostProfile.current.baseBranch,
  }.contains(await git.branch().orThrow())) {
    throw GateError(
      'specs live on the feature branch: run just feature-start TOPIC=$name, '
      'which creates this spec in the worktree',
    );
  }
  final String path = '${Plan.dirOf(name)}/requirements.md';
  if (ws.exists(path)) {
    throw GateError('$path already exists');
  }

  final String owner = (await git.run(<String>[
    'config',
    'user.name',
  ]).orThrow()).stdout.trim();
  final String? versionFile = HostProfile.current.versionPubspec;
  final String? version = versionFile == null || !ws.exists(versionFile)
      ? null
      : RegExp(
          r'^version:\s*(\S+)',
          multiLine: true,
        ).firstMatch(ws.read(versionFile))?[1];
  String issueCell = '_none_';
  if (issue != null && issue.isNotEmpty) {
    final String remote = await git.out(<String>[
      'remote',
      'get-url',
      'origin',
    ]).orThrow();
    final String? url = issueUrl(remote, issue);
    issueCell = url == null ? '#$issue' : '[#$issue]($url)';
  }

  ws.write(
    path,
    renderTemplate(ws.read(templatePath), <String, String>{
      'title': titleOf(name),
      'topic': name,
      'date': isoDate(now),
      'owner': owner.isEmpty ? '_unknown_' : owner,
      'version': version ?? '_unknown_',
      'issue': issueCell,
      'milestone': '—',
    }),
  );
  return GateResult(
    'new-spec',
    ok: true,
    summary:
        'created $path — fill it in, then run /agentctl:plan-feature $name',
    data: <String, Object?>{'path': path},
  );
}

class ChainProgress {
  ChainProgress(this.tag, this.name, this.status, this.commits, this.updated);

  final String tag;
  final String name;
  final String status;
  final String commits;
  final String updated;

  String get row => '| $tag | $name | $status | $commits | $updated |';
}

const Set<String> progressStatuses = <String>{
  'pending',
  'in_progress',
  'halted',
  'done',
};

String _label(String status) => switch (status) {
  'in_progress' => 'In progress',
  'halted' => 'Halted',
  'done' => 'Done',
  _ => 'Pending',
};

Map<String, (String, String)> previousRows(String doc) {
  final String? block = RegExp(
    '<!-- progress:start -->(.*?)<!-- progress:end -->',
    dotAll: true,
  ).firstMatch(doc)?[1];
  if (block == null) {
    return const <String, (String, String)>{};
  }
  return <String, (String, String)>{
    for (final RegExpMatch m in RegExp(
      r'^\|\s*(\d\d)\s*\|[^|]*\|\s*([^|]+?)\s*\|[^|]*\|\s*([^|]+?)\s*\|',
      multiLine: true,
    ).allMatches(block))
      m[1]!: (m[2]!, m[3]!),
  };
}

String renderProgress(List<ChainProgress> rows) => <String>[
  '| Chain | What | Status | Commits | Updated |',
  '| --- | --- | --- | --- | --- |',
  for (final ChainProgress r in rows) r.row,
].join('\n');

String applyProgress(
  String doc,
  String table,
  String overall,
  String date, {
  String? pr,
}) {
  String out = doc.replaceFirstMapped(
    RegExp('(<!-- progress:start -->).*?(<!-- progress:end -->)', dotAll: true),
    (Match m) => '${m[1]}\n$table\n${m[2]}',
  );
  String cell(String text, String key, String value) => text.replaceFirstMapped(
    RegExp('^(\\|\\s*\\*\\*$key\\*\\*\\s*\\|).*\$', multiLine: true),
    (Match m) => '${m[1]} $value |',
  );
  out = cell(out, 'Status', overall);
  out = cell(out, 'Last updated', date);
  if (pr != null) {
    out = cell(out, 'PR', pr);
  }
  return setFrontmatterStatus(out, overall);
}

String setFrontmatterValue(String doc, String key, String value) {
  final RegExpMatch? m = RegExp(
    r'^---\r?\n.*?\r?\n---',
    dotAll: true,
  ).firstMatch(doc);
  if (m == null) {
    return doc;
  }
  final RegExp existing = RegExp(
    '^${RegExp.escape(key)}:.*\$',
    multiLine: true,
  );
  final String front = m[0]!;
  return doc.replaceRange(
    m.start,
    m.end,
    existing.hasMatch(front)
        ? front.replaceFirst(existing, '$key: $value')
        : '${front.substring(0, front.length - 3)}$key: $value\n---',
  );
}

String setFrontmatterStatus(String doc, String status) {
  final RegExpMatch? front = RegExp(
    r'^---\r?\n.*?\r?\n---',
    dotAll: true,
  ).firstMatch(doc);
  final bool hasStatus =
      front != null && RegExp('^status:', multiLine: true).hasMatch(front[0]!);
  return hasStatus ? setFrontmatterValue(doc, 'status', status) : doc;
}

Future<GateResult> progress(
  Workspace ws,
  GitRepositoryInterface git,
  String topic,
  DateTime now, {
  int? chain,
  String? status,
}) async {
  if (status != null && !progressStatuses.contains(status)) {
    throw GateError('--status must be one of ${progressStatuses.join('|')}');
  }
  final Plan plan = Plan.load(ws, topic);
  final String doc = ws.read(plan.requirements);
  final String date = isoDate(now);
  final _ProgressContext cx = _ProgressContext(
    git,
    RegExp.escape(topic),
    date,
    chain,
    status,
    previousRows(doc),
  );

  final List<ChainProgress> rows = <ChainProgress>[];
  for (final Chain c in plan.chains) {
    rows.add(await _chainRow(cx, c));
  }
  final String overall = _overallStatus(rows);
  final String? pr = await _prUrl(ws, topic);

  ws.write(
    plan.requirements,
    applyProgress(doc, renderProgress(rows), overall, date, pr: pr),
  );
  return _progressResult(plan, overall, rows);
}

GateResult _progressResult(
  Plan plan,
  String overall,
  List<ChainProgress> rows,
) => GateResult(
  'progress',
  ok: true,
  summary: '${plan.requirements}: $overall',
  data: <String, Object?>{
    'status': overall,
    'chains': <String, String>{
      for (final ChainProgress r in rows) r.tag: r.status,
    },
  },
);

class _ProgressContext {
  _ProgressContext(
    this.git,
    this.topicRe,
    this.date,
    this.chain,
    this.status,
    this.previous,
  );

  final GitRepositoryInterface git;
  final String topicRe;
  final String date;
  final int? chain;
  final String? status;
  final Map<String, (String, String)> previous;
}

Future<ChainProgress> _chainRow(_ProgressContext cx, Chain c) async {
  final String? wrapup = await cx.git.findTrailerCommit(<String, String>{
    'Topic': cx.topicRe,
    'Chain': c.tag,
    'Phase': 'wrapup',
  }).orThrow();
  final int steps = await _countDoneSteps(cx.git, cx.topicRe, c);
  final (String, String)? before = cx.previous[c.tag];
  final String label = _rowLabel(
    wrapup,
    steps,
    _forcedLabel(cx, c),
    before?.$1,
  );
  final bool touched =
      cx.chain == c.number || label != (before?.$1 ?? 'Pending');
  return ChainProgress(
    c.tag,
    titleOf(c.name.substring(3)),
    label,
    _commitsCell(wrapup, steps, c.steps.length),
    touched ? cx.date : (before?.$2 ?? '—'),
  );
}

Future<int> _countDoneSteps(
  GitRepositoryInterface git,
  String topicRe,
  Chain c,
) async {
  int steps = 0;
  for (final Step s in c.steps) {
    final String? done = await git.findTrailerCommit(<String, String>{
      'Topic': topicRe,
      'Step': RegExp.escape(s.id),
      'Phase': 'done',
    }).orThrow();
    if (done != null) {
      steps++;
    }
  }
  return steps;
}

String? _forcedLabel(_ProgressContext cx, Chain c) {
  final String? status = cx.status;
  return cx.chain == c.number && status != null ? _label(status) : null;
}

String _rowLabel(String? wrapup, int steps, String? forced, String? prev) {
  if (wrapup != null) {
    return 'Done';
  }
  if (forced != null) {
    return forced;
  }
  if (prev != null && prev != 'Pending') {
    return prev;
  }
  return steps > 0 ? 'In progress' : 'Pending';
}

String _commitsCell(String? wrapup, int steps, int total) => wrapup != null
    ? '$steps/$total steps · wrap-up `${wrapup.substring(0, 8)}`'
    : '$steps/$total steps';

String _overallStatus(List<ChainProgress> rows) {
  if (rows.isNotEmpty && rows.every((ChainProgress r) => r.status == 'Done')) {
    return 'Done';
  }
  if (rows.any((ChainProgress r) => r.status != 'Pending')) {
    return 'In progress';
  }
  return 'Planned';
}

Future<String?> _prUrl(Workspace ws, String topic) async {
  final ProcResult prResult = await ws.run('gh', <String>[
    'pr',
    'view',
    'feat/$topic',
    '--json',
    'url',
    '--jq',
    '.url',
  ]);
  return prResult.ok && prResult.stdout.trim().startsWith('http')
      ? prResult.stdout.trim()
      : null;
}
