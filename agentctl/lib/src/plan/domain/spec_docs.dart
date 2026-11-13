import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/workspace.dart';
import 'spec.dart';

const templatePath = 'docs/_templates/spec_requirements.md';

String isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// `browse_page` → `Browse page`.
String titleOf(String name) {
  final words = name.split(RegExp(r'[_-]+')).where((w) => w.isNotEmpty);
  final text = words.join(' ');
  return text.isEmpty ? name : text[0].toUpperCase() + text.substring(1);
}

/// `git@github.com:o/r.git` or `https://github.com/o/r(.git)` → issue URL.
String? issueUrl(String remote, String number) {
  final m = RegExp(r'github\.com[:/]([^/]+)/(.+?)(\.git)?$')
      .firstMatch(remote.trim());
  return m == null ? null : 'https://github.com/${m[1]}/${m[2]}/issues/$number';
}

String renderTemplate(String template, Map<String, String> values) => template
    .replaceAllMapped(RegExp(r'\{\{(\w+)\}\}'), (m) => values[m[1]] ?? m[0]!);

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
  if (const {'main', 'dev'}.contains(await git.branch().orThrow())) {
    throw GateError(
      'specs live on the feature branch: run just feature-start TOPIC=$name, '
      'which creates this spec in the worktree',
    );
  }
  final path = '${Plan.dirOf(name)}/requirements.md';
  if (ws.exists(path)) throw GateError('$path already exists');

  final owner = (await git.run([
    'config',
    'user.name',
  ]).orThrow()).stdout.trim();
  final version = RegExp(
    r'^version:\s*(\S+)',
    multiLine: true,
  ).firstMatch(ws.read('apps/smriti/pubspec.yaml'))?[1];
  String issueCell = '_none_';
  if (issue != null && issue.isNotEmpty) {
    final remote = await git.out(['remote', 'get-url', 'origin']).orThrow();
    final url = issueUrl(remote, issue);
    issueCell = url == null ? '#$issue' : '[#$issue]($url)';
  }

  ws.write(
    path,
    renderTemplate(ws.read(templatePath), {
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
    summary: 'created $path — fill it in, then run /plan-feature $name',
    data: {'path': path},
  );
}

/// One Progress row.
class ChainProgress {
  ChainProgress(this.tag, this.name, this.status, this.commits, this.updated);

  final String tag;
  final String name;
  final String status;
  final String commits;
  final String updated;

  String get row => '| $tag | $name | $status | $commits | $updated |';
}

const progressStatuses = {'pending', 'in_progress', 'halted', 'done'};

String _label(String status) => switch (status) {
  'in_progress' => 'In progress',
  'halted' => 'Halted',
  'done' => 'Done',
  _ => 'Pending',
};

/// `(status, updated)` already in the block, by chain tag.
Map<String, (String, String)> previousRows(String doc) {
  final block = RegExp(
    r'<!-- progress:start -->(.*?)<!-- progress:end -->',
    dotAll: true,
  ).firstMatch(doc)?[1];
  if (block == null) return const {};
  return {
    for (final m in RegExp(
      r'^\|\s*(\d\d)\s*\|[^|]*\|\s*([^|]+?)\s*\|[^|]*\|\s*([^|]+?)\s*\|',
      multiLine: true,
    ).allMatches(block))
      m[1]!: (m[2]!, m[3]!),
  };
}

String renderProgress(List<ChainProgress> rows) => [
  '| Chain | What | Status | Commits | Updated |',
  '| --- | --- | --- | --- | --- |',
  for (final r in rows) r.row,
].join('\n');

/// Replaces the progress block and the Status / Last updated / PR cells.
String applyProgress(
  String doc,
  String table,
  String overall,
  String date, {
  String? pr,
}) {
  var out = doc.replaceFirstMapped(
    RegExp(
      r'(<!-- progress:start -->).*?(<!-- progress:end -->)',
      dotAll: true,
    ),
    (m) => '${m[1]}\n$table\n${m[2]}',
  );
  String cell(String text, String key, String value) => text.replaceFirstMapped(
    RegExp('^(\\|\\s*\\*\\*$key\\*\\*\\s*\\|).*\$', multiLine: true),
    (m) => '${m[1]} $value |',
  );
  out = cell(out, 'Status', overall);
  out = cell(out, 'Last updated', date);
  if (pr != null) out = cell(out, 'PR', pr);
  return setFrontmatterStatus(out, overall);
}

/// Sets [key] in the leading frontmatter, replacing it or appending it. A doc
/// without frontmatter is returned as is.
String setFrontmatterValue(String doc, String key, String value) {
  final m = RegExp(r'^---\r?\n.*?\r?\n---', dotAll: true).firstMatch(doc);
  if (m == null) return doc;
  final existing = RegExp('^${RegExp.escape(key)}:.*\$', multiLine: true);
  final front = m[0]!;
  return doc.replaceRange(
    m.start,
    m.end,
    existing.hasMatch(front)
        ? front.replaceFirst(existing, '$key: $value')
        : '${front.substring(0, front.length - 3)}$key: $value\n---',
  );
}

/// Mirrors the Status cell into the `status:` property that Obsidian Bases
/// read. Only an existing key in leading frontmatter is rewritten.
String setFrontmatterStatus(String doc, String status) {
  final front = RegExp(r'^---\r?\n.*?\r?\n---', dotAll: true).firstMatch(doc);
  final hasStatus =
      front != null && RegExp(r'^status:', multiLine: true).hasMatch(front[0]!);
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
  final plan = Plan.load(ws, topic);
  final doc = ws.read(plan.requirements);
  final previous = previousRows(doc);
  final date = isoDate(now);

  final rows = <ChainProgress>[];
  for (final c in plan.chains) {
    final topicRe = RegExp.escape(topic);
    final wrapup = await git.findTrailerCommit({
      'Topic': topicRe,
      'Chain': c.tag,
      'Phase': 'wrapup',
    }).orThrow();
    var steps = 0;
    for (final s in c.steps) {
      final done = await git.findTrailerCommit({
        'Topic': topicRe,
        'Step': RegExp.escape(s.id),
        'Phase': 'done',
      }).orThrow();
      if (done != null) steps++;
    }
    final String label;
    if (wrapup != null) {
      label = 'Done';
    } else if (chain == c.number && status != null) {
      label = _label(status);
    } else if (previous[c.tag]?.$1 case final prev? when prev != 'Pending') {
      label = prev;
    } else {
      label = steps > 0 ? 'In progress' : 'Pending';
    }
    final commits = wrapup != null
        ? '$steps/${c.steps.length} steps · wrap-up `${wrapup.substring(0, 8)}`'
        : '$steps/${c.steps.length} steps';
    final before = previous[c.tag];
    final touched = chain == c.number || label != (before?.$1 ?? 'Pending');
    rows.add(
      ChainProgress(
        c.tag,
        titleOf(c.name.substring(3)),
        label,
        commits,
        touched ? date : (before?.$2 ?? '—'),
      ),
    );
  }

  final String overall;
  if (rows.isNotEmpty && rows.every((r) => r.status == 'Done')) {
    overall = 'Done';
  } else if (rows.any((r) => r.status != 'Pending')) {
    overall = 'In progress';
  } else {
    overall = 'Planned';
  }

  final prResult = await ws.run('gh', [
    'pr',
    'view',
    'feat/$topic',
    '--json',
    'url',
    '--jq',
    '.url',
  ]);
  final pr = prResult.ok && prResult.stdout.trim().startsWith('http')
      ? prResult.stdout.trim()
      : null;

  ws.write(
    plan.requirements,
    applyProgress(doc, renderProgress(rows), overall, date, pr: pr),
  );
  return GateResult(
    'progress',
    ok: true,
    summary: '${plan.requirements}: $overall',
    data: {
      'status': overall,
      'chains': {for (final r in rows) r.tag: r.status},
    },
  );
}
