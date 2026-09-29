import 'dart:convert';
import 'dart:io';

import '../result.dart';
import '../shell.dart';

class PullRequest {
  const PullRequest(this.number, this.url, this.state, {this.isDraft = false});

  final int number;
  final String url;

  /// `OPEN`, `CLOSED` or `MERGED`.
  final String state;
  final bool isDraft;

  bool get merged => state == 'MERGED';
}

class Issue {
  const Issue(this.number, this.url, this.state);

  final int number;
  final String url;
  final String state;

  bool get open => state == 'OPEN';
}

/// An inline review comment on the new side of a PR's diff.
class ReviewComment {
  const ReviewComment(this.path, this.line, this.body);

  final String path;
  final int line;
  final String body;
}

/// Everything the workflow does on GitHub. Only the orchestrator talks to
/// GitHub; agents have no `gh` and no network route to it.
abstract interface class GitHub {
  Future<PullRequest?> findPr({required String head, String? base});
  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  });
  Future<void> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
  });
  Future<void> markReady(int number);
  Future<void> commentPr(int number, String body);

  /// A `COMMENT` review; comments GitHub rejects (a line outside the diff)
  /// are folded into the review body instead.
  Future<void> review(int number, String body, List<ReviewComment> comments);

  Future<Issue?> findIssue(String titlePrefix);
  Future<Issue> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  });
  Future<Issue> issue(int number);
  Future<void> addSubIssue(int parent, int child);
  Future<void> closeIssue(int number, {String? comment});
  Future<void> ensureLabel(String name, String color, String description);
}

class GhCli implements GitHub {
  GhCli(this.shell, this.cwd);

  final Shell shell;
  final String cwd;

  Future<String> _gh(List<String> args, {String? input}) async {
    final ProcResult r;
    if (input == null) {
      r = await shell.run('gh', args, cwd: cwd);
    } else {
      final file = File(
        '${Directory.systemTemp.createTempSync('agentctl_gh_').path}/in',
      )..writeAsStringSync(input);
      try {
        r = await shell.run('gh', [
          ...args.map((a) => a == '@INPUT' ? file.path : a),
        ], cwd: cwd);
      } finally {
        file.parent.deleteSync(recursive: true);
      }
    }
    if (!r.ok) {
      throw GateError('gh ${args.take(3).join(' ')} failed: ${r.output}');
    }
    return r.stdout.trim();
  }

  PullRequest _pr(Map<String, Object?> j) => PullRequest(
    (j['number']! as num).toInt(),
    '${j['url']}',
    '${j['state']}',
    isDraft: j['isDraft'] == true,
  );

  @override
  Future<PullRequest?> findPr({required String head, String? base}) async {
    final out = await _gh([
      'pr',
      'list',
      '--head',
      head,
      if (base != null) ...['--base', base],
      '--state',
      'all',
      '--json',
      'number,url,state,isDraft',
    ]);
    final list = (jsonDecode(out) as List).cast<Map<String, Object?>>();
    if (list.isEmpty) return null;
    // Prefer an open or merged PR over a closed one.
    list.sort(
      (a, b) => ('${a['state']}' == 'CLOSED' ? 1 : 0).compareTo(
        '${b['state']}' == 'CLOSED' ? 1 : 0,
      ),
    );
    return _pr(list.first);
  }

  @override
  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) async {
    await _gh([
      'pr',
      'create',
      '--head',
      head,
      '--base',
      base,
      '--title',
      title,
      '--body-file',
      '@INPUT',
      if (draft) '--draft',
    ], input: body);
    return (await findPr(head: head, base: base))!;
  }

  @override
  Future<void> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
  }) async {
    if (body == null && addLabels.isEmpty && removeLabels.isEmpty) return;
    await _gh([
      'pr',
      'edit',
      '$number',
      if (body != null) ...['--body-file', '@INPUT'],
      for (final l in addLabels) ...['--add-label', l],
      for (final l in removeLabels) ...['--remove-label', l],
    ], input: body);
  }

  @override
  Future<void> markReady(int number) async {
    await _gh(['pr', 'ready', '$number']);
  }

  @override
  Future<void> commentPr(int number, String body) async {
    await _gh([
      'pr',
      'comment',
      '$number',
      '--body-file',
      '@INPUT',
    ], input: body);
  }

  @override
  Future<void> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async {
    Future<void> post(String text, List<ReviewComment> inline) => _gh(
      [
        'api',
        'repos/{owner}/{repo}/pulls/$number/reviews',
        '--method',
        'POST',
        '--input',
        '@INPUT',
      ],
      input: jsonEncode({
        'event': 'COMMENT',
        'body': text,
        'comments': [
          for (final c in inline)
            {'path': c.path, 'line': c.line, 'side': 'RIGHT', 'body': c.body},
        ],
      }),
    );
    try {
      await post(body, comments);
    } on GateError {
      final folded = [
        body,
        for (final c in comments) '---\n**`${c.path}:${c.line}`**\n\n${c.body}',
      ].join('\n\n');
      await post(folded, const []);
    }
  }

  @override
  Future<Issue?> findIssue(String titlePrefix) async {
    final out = await _gh([
      'issue',
      'list',
      '--state',
      'all',
      '--search',
      '"$titlePrefix" in:title',
      '--json',
      'number,url,state,title',
      '--limit',
      '50',
    ]);
    for (final j in (jsonDecode(out) as List).cast<Map<String, Object?>>()) {
      if ('${j['title']}'.startsWith(titlePrefix)) {
        return Issue(
          (j['number']! as num).toInt(),
          '${j['url']}',
          '${j['state']}',
        );
      }
    }
    return null;
  }

  @override
  Future<Issue> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  }) async {
    final url = await _gh([
      'issue',
      'create',
      '--title',
      title,
      '--body-file',
      '@INPUT',
      for (final l in labels) ...['--label', l],
      if (assignMe) ...['--assignee', '@me'],
    ], input: body);
    final number = int.parse(url.split('/').last);
    return Issue(number, url, 'OPEN');
  }

  @override
  Future<Issue> issue(int number) async {
    final j = jsonDecode(
      await _gh(['issue', 'view', '$number', '--json', 'number,url,state']),
    ) as Map<String, Object?>;
    return Issue((j['number']! as num).toInt(), '${j['url']}', '${j['state']}');
  }

  @override
  Future<void> addSubIssue(int parent, int child) async {
    final id = await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$child',
      '--jq',
      '.id',
    ]);
    try {
      await _gh([
        'api',
        'repos/{owner}/{repo}/issues/$parent/sub_issues',
        '--method',
        'POST',
        '-F',
        'sub_issue_id=$id',
      ]);
    } on GateError catch (e) {
      // Already a sub-issue: nothing to do.
      if (!e.message.contains('already')) rethrow;
    }
  }

  @override
  Future<void> closeIssue(int number, {String? comment}) async {
    await _gh([
      'issue',
      'close',
      '$number',
      if (comment != null) ...['--comment', comment],
    ]);
  }

  @override
  Future<void> ensureLabel(
    String name,
    String color,
    String description,
  ) async {
    await _gh([
      'label',
      'create',
      name,
      '--color',
      color,
      '--description',
      description,
      '--force',
    ]);
  }
}

/// Labels the workflow sets on chain PRs, and the spec-defect issue label.
const workflowLabels = {
  'agent:running': ('1D76DB', 'An agentctl chain run is in progress'),
  'agent:halted': ('D93F0B', 'The chain run halted and needs a human'),
  'agent:ready': ('0E8A16', 'The chain run finished; ready for review'),
  'spec-defect': ('B60205', 'The plan or requirements are wrong'),
};
