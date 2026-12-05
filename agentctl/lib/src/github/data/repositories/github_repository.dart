import 'dart:convert';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/infra_failure.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/github/data/datasources/gh_command.dart';
import 'package:agentctl/src/github/data/models/pull_request_dto.dart';
import 'package:agentctl/src/github/data/repositories/gh_posting.dart';
import 'package:agentctl/src/github/data/repositories/github_issues.dart';
import 'package:agentctl/src/github/data/repositories/issue_forwards.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@Injectable(as: GitHubRepositoryInterface)
class GitHubRepository with IssueForwards {
  GitHubRepository(this.ws, this.retry) : issues = GitHubIssues(ws, retry);

  final Workspace ws;
  final InfraRetry retry;
  @override
  final GitHubIssues issues;

  Future<String> _gh(List<String> args, {String? input}) => ghCommand(
    ws.shell,
    ws.root,
    args,
    input: input,
    retry: retry,
    files: ws.files,
  ).orThrow();

  Future<String> _once(List<String> args, {String? input}) => ghCommand(
    ws.shell,
    ws.root,
    args,
    input: input,
    files: ws.files,
  ).orThrow();

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() body) async {
    try {
      return right(await body());
    } on GateError catch (e) {
      return left(fromThrown(e));
    }
  }

  Future<Either<Failure, Unit>> _unit(Future<void> Function() body) =>
      _guard(() async {
        await body();
        return unit;
      });

  Future<void> _postOnce(
    String what,
    String marker,
    String listPath,
    Future<void> Function() post,
  ) {
    bool tried = false;
    return retry.run(what, () async {
      if (tried &&
          (await listBodies(
            listPath,
            _once,
          )).any((String b) => b.contains(marker))) {
        return;
      }
      tried = true;
      await post();
    });
  }

  PullRequest _pr(Map<String, Object?> j) =>
      PullRequestDto.fromJson(j).toEntity();

  @override
  Future<Either<Failure, PullRequest?>> findPr({
    required String head,
    String? base,
  }) => _guard(() => _findPr(_gh, head: head, base: base));

  Future<PullRequest?> _findPr(
    GhRun run, {
    required String head,
    String? base,
  }) async {
    final String out = await run(<String>[
      'pr',
      'list',
      '--head',
      head,
      if (base != null) ...<String>['--base', base],
      '--state',
      'all',
      '--json',
      'number,url,state,isDraft,baseRefName,headRefOid,body,closingIssuesReferences',
    ]);
    final List<Map<String, Object?>> list = (jsonDecode(out) as List<Object?>)
        .cast<Map<String, Object?>>();
    if (list.isEmpty) {
      return null;
    }
    list.sort(
      (Map<String, Object?> a, Map<String, Object?> b) =>
          ('${a['state']}' == 'CLOSED' ? 1 : 0).compareTo(
            '${b['state']}' == 'CLOSED' ? 1 : 0,
          ),
    );
    return _pr(list.first);
  }

  @override
  Future<Either<Failure, Map<String, PullRequest>>> findPrs({
    required String headPrefix,
  }) => _guard(() async {
    const String fields =
        'number,url,state,isDraft,baseRefName,headRefName,headRefOid,body,'
        'closingIssuesReferences';
    final String searched = await _gh(<String>[
      'pr',
      'list',
      '--search',
      'head:$headPrefix',
      '--state',
      'all',
      '--limit',
      '200',
      '--json',
      fields,
    ]);
    // ponytail: The search index can lag a new PR by an hour, so the open PR
    // list is queried as well, since it never lags.
    final String open = await _gh(<String>[
      'pr',
      'list',
      '--state',
      'open',
      '--limit',
      '200',
      '--json',
      fields,
    ]);
    final Map<String, PullRequest> found = <String, PullRequest>{};
    for (final Map<String, Object?> j in <Map<String, Object?>>[
      ...(jsonDecode(searched) as List<Object?>).cast<Map<String, Object?>>(),
      ...(jsonDecode(open) as List<Object?>).cast<Map<String, Object?>>(),
    ]) {
      final PullRequest pr = _pr(j);
      // ponytail: GitHub search matches loosely, so found PRs must still pass
      // the `headPrefix` check.
      if (!pr.head.startsWith(headPrefix)) {
        continue;
      }
      final PullRequest? known = found[pr.head];
      if (known == null || (known.state == 'CLOSED' && pr.state != 'CLOSED')) {
        found[pr.head] = pr;
      }
    }
    return found;
  });

  @override
  Future<Either<Failure, PullRequest>> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) {
    bool tried = false;
    return _guard(
      () => retry.run('gh pr create', () async {
        if (tried) {
          // ponytail: The first try may have posted before the connection
          // dropped, so the marker is checked before a retry posts again.
          final PullRequest? made = await _findPr(
            _once,
            head: head,
            base: base,
          );
          if (made != null) {
            return made;
          }
        }
        tried = true;
        await _once(<String>[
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
        return (await _findPr(_once, head: head, base: base))!;
      }),
    );
  }

  @override
  Future<Either<Failure, Unit>> editPr(
    int number, {
    String? body,
    List<String> addLabels = const <String>[],
    List<String> removeLabels = const <String>[],
    String? base,
  }) => _unit(() async {
    if (body == null &&
        addLabels.isEmpty &&
        removeLabels.isEmpty &&
        base == null) {
      return;
    }
    await _gh(<String>[
      'pr',
      'edit',
      '$number',
      if (body != null) ...<String>['--body-file', '@INPUT'],
      for (final String l in addLabels) ...<String>['--add-label', l],
      for (final String l in removeLabels) ...<String>['--remove-label', l],
      if (base != null) ...<String>['--base', base],
    ], input: body);
  });

  @override
  Future<Either<Failure, Unit>> markReady(int number) =>
      _unit(() => _gh(<String>['pr', 'ready', '$number']));

  String? _defaultBranch;

  @override
  Future<Either<Failure, String>> defaultBranch() => _guard(
    () async => _defaultBranch ??= await _gh(<String>[
      'repo',
      'view',
      '--json',
      'defaultBranchRef',
      '--jq',
      '.defaultBranchRef.name',
    ]),
  );

  Future<void> _comment(String kind, int number, String body) {
    final String marker = newMarker();
    return _postOnce(
      'gh $kind comment',
      marker,
      'repos/{owner}/{repo}/issues/$number/comments',
      () => _once(<String>[
        kind,
        'comment',
        '$number',
        '--body-file',
        '@INPUT',
      ], input: '${body.trimRight()}\n\n$marker\n'),
    );
  }

  @override
  Future<Either<Failure, Unit>> commentPr(int number, String body) =>
      _unit(() => _comment('pr', number, body));

  @override
  Future<Either<Failure, Unit>> commentIssue(int number, String body) =>
      _unit(() => _comment('issue', number, body));

  @override
  Future<Either<Failure, Unit>> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async {
    Future<void> post(String text, List<ReviewComment> inline) {
      final String marker = newMarker();
      return _postOnce(
        'gh api reviews',
        marker,
        'repos/{owner}/{repo}/pulls/$number/reviews',
        () => _once(
          <String>[
            'api',
            'repos/{owner}/{repo}/pulls/$number/reviews',
            '--method',
            'POST',
            '--input',
            '@INPUT',
          ],
          input: jsonEncode(<String, Object>{
            'event': 'COMMENT',
            'body': '${text.trimRight()}\n\n$marker',
            'comments': <Map<String, Object>>[
              for (final ReviewComment c in inline)
                <String, Object>{
                  'path': c.path,
                  'line': c.line,
                  'side': 'RIGHT',
                  'body': c.body,
                },
            ],
          }),
        ),
      );
    }

    return _unit(() async {
      try {
        await post(body, comments);
      } on InfraFailure {
        rethrow;
      } on GateError {
        final String folded = <String>[
          body,
          for (final ReviewComment c in comments)
            '---\n**`${c.path}:${c.line}`**\n\n${c.body}',
        ].join('\n\n');
        await post(folded, const <ReviewComment>[]);
      }
    });
  }

  @override
  Future<Either<Failure, List<String>>> reviewComments(int number) => _guard(
    () => listBodies('repos/{owner}/{repo}/pulls/$number/comments', _gh),
  );

  @override
  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  ) => _unit(() async {
    final String path = 'repos/{owner}/{repo}/pulls/$number/comments';
    final List<String> lines = const LineSplitter().convert(
      await _gh(<String>[
        'api',
        path,
        '--paginate',
        '--jq',
        '.[] | select(.in_reply_to_id == null) | [.id, .body] | @json',
      ]),
    );
    int? target;
    for (final String line in lines) {
      if (line.trim().isEmpty) {
        continue;
      }
      final [Object? commentId, Object? text] =
          jsonDecode(line) as List<Object?>;
      if ('$text'.startsWith('**$id ·')) {
        target = (commentId! as num).toInt();
        break;
      }
    }
    if (target == null) {
      return _comment('pr', number, body);
    }
    final String marker = newMarker();
    await _postOnce(
      'gh api reply',
      marker,
      path,
      () => _once(
        <String>[
          'api',
          '$path/$target/replies',
          '--method',
          'POST',
          '--input',
          '@INPUT',
        ],
        input: jsonEncode(<String, String>{
          'body': '${body.trimRight()}\n\n$marker',
        }),
      ),
    );
  });
}
