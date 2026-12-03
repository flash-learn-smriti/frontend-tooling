import 'dart:convert';
import 'dart:math';

import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

import '../../../core/failure.dart';
import '../../../core/failure_bridge.dart';
import '../../../core/infra_failure.dart';
import '../../../core/result.dart';
import '../../../workspace/domain/retry.dart';
import '../../../workspace/domain/workspace.dart';
import '../../domain/entities/github_entities.dart';
import '../../domain/repositories/git_hub_repository_interface.dart';
import '../datasources/gh_command.dart';
import '../models/pull_request_dto.dart';
import 'github_issues.dart';
import 'issue_forwards.dart';

typedef _Gh = Future<String> Function(List<String> args, {String? input});

/// The PR, comment and review half of the `gh` calls; the rest is forwarded to
/// [GitHubIssues]. Inside, a failure throws and the public methods fold it
/// into a `Left`.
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

  /// One try, for a call inside a [retry] of its own.
  Future<String> _once(List<String> args, {String? input}) => ghCommand(
    ws.shell,
    ws.root,
    args,
    input: input,
    files: ws.files,
  ).orThrow();

  /// [body] with a thrown gate error or exhausted retry as a `Left`.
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

  static final _random = Random.secure();

  /// Ends a body that a retry must not post twice: unique per call, so a
  /// marker found on GitHub is always this call's own earlier try.
  static String _newMarker() {
    final nonce = [
      for (var i = 0; i < 6; i++)
        _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    return '<!-- agentctl:$nonce -->';
  }

  /// The `body` of every item `gh api <path>` lists, oldest first.
  Future<List<String>> _bodies(String path, _Gh run) async => [
    for (final line in const LineSplitter().convert(
      await run(['api', path, '--paginate', '--jq', '.[].body | @json']),
    ))
      if (line.trim().isNotEmpty) jsonDecode(line) as String,
  ];

  /// [post] once, then again after a transient failure, unless GitHub already
  /// holds [marker] in the bodies at [listPath]: the first try got through.
  Future<void> _postOnce(
    String what,
    String marker,
    String listPath,
    Future<void> Function() post,
  ) {
    var tried = false;
    return retry.run(what, () async {
      if (tried &&
          (await _bodies(listPath, _once)).any((b) => b.contains(marker))) {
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
    _Gh run, {
    required String head,
    String? base,
  }) async {
    final out = await run([
      'pr',
      'list',
      '--head',
      head,
      if (base != null) ...['--base', base],
      '--state',
      'all',
      '--json',
      'number,url,state,isDraft,baseRefName,headRefOid,body,'
          'closingIssuesReferences',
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
  Future<Either<Failure, Map<String, PullRequest>>> findPrs({
    required String headPrefix,
  }) => _guard(() async {
    const fields =
        'number,url,state,isDraft,baseRefName,headRefName,headRefOid,body,'
        'closingIssuesReferences';
    final searched = await _gh([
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
    // The search index can lag a new PR by an hour; the open list never does.
    final open = await _gh([
      'pr',
      'list',
      '--state',
      'open',
      '--limit',
      '200',
      '--json',
      fields,
    ]);
    final found = <String, PullRequest>{};
    for (final j in [
      ...(jsonDecode(searched) as List).cast<Map<String, Object?>>(),
      ...(jsonDecode(open) as List).cast<Map<String, Object?>>(),
    ]) {
      final pr = _pr(j);
      // The search matches loosely; the prefix is the contract.
      if (!pr.head.startsWith(headPrefix)) continue;
      final known = found[pr.head];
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
    var tried = false;
    return _guard(
      () => retry.run('gh pr create', () async {
        if (tried) {
          // The first try may have got through before the connection dropped.
          final made = await _findPr(_once, head: head, base: base);
          if (made != null) return made;
        }
        tried = true;
        await _once([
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
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
    String? base,
  }) => _unit(() async {
    if (body == null &&
        addLabels.isEmpty &&
        removeLabels.isEmpty &&
        base == null) {
      return;
    }
    await _gh([
      'pr',
      'edit',
      '$number',
      if (body != null) ...['--body-file', '@INPUT'],
      for (final l in addLabels) ...['--add-label', l],
      for (final l in removeLabels) ...['--remove-label', l],
      if (base != null) ...['--base', base],
    ], input: body);
  });

  @override
  Future<Either<Failure, Unit>> markReady(int number) =>
      _unit(() => _gh(['pr', 'ready', '$number']));

  String? _defaultBranch;

  @override
  Future<Either<Failure, String>> defaultBranch() => _guard(
    () async => _defaultBranch ??= await _gh([
      'repo',
      'view',
      '--json',
      'defaultBranchRef',
      '--jq',
      '.defaultBranchRef.name',
    ]),
  );

  /// A PR's conversation comments are its issue's.
  Future<void> _comment(String kind, int number, String body) {
    final marker = _newMarker();
    return _postOnce(
      'gh $kind comment',
      marker,
      'repos/{owner}/{repo}/issues/$number/comments',
      () => _once([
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
      final marker = _newMarker();
      return _postOnce(
        'gh api reviews',
        marker,
        'repos/{owner}/{repo}/pulls/$number/reviews',
        () => _once(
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
            'body': '${text.trimRight()}\n\n$marker',
            'comments': [
              for (final c in inline)
                {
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
        // GitHub is unreachable, not unhappy with a line: folding would only
        // send the same post again.
        rethrow;
      } on GateError {
        final folded = [
          body,
          for (final c in comments)
            '---\n**`${c.path}:${c.line}`**\n\n${c.body}',
        ].join('\n\n');
        await post(folded, const []);
      }
    });
  }

  @override
  Future<Either<Failure, List<String>>> reviewComments(int number) =>
      _guard(() => _bodies('repos/{owner}/{repo}/pulls/$number/comments', _gh));

  @override
  Future<Either<Failure, Unit>> replyToFinding(
    int number,
    String id,
    String body,
  ) => _unit(() async {
    final path = 'repos/{owner}/{repo}/pulls/$number/comments';
    // Top-level comments only: a reply quoting the finding is not it.
    final lines = const LineSplitter().convert(
      await _gh([
        'api',
        path,
        '--paginate',
        '--jq',
        '.[] | select(.in_reply_to_id == null) | [.id, .body] | @json',
      ]),
    );
    int? target;
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final [Object? commentId, Object? text] =
          jsonDecode(line) as List<Object?>;
      if ('$text'.startsWith('**$id ·')) {
        target = (commentId! as num).toInt();
        break;
      }
    }
    if (target == null) return _comment('pr', number, body);
    final marker = _newMarker();
    await _postOnce(
      'gh api reply',
      marker,
      path,
      () => _once([
        'api',
        '$path/$target/replies',
        '--method',
        'POST',
        '--input',
        '@INPUT',
      ], input: jsonEncode({'body': '${body.trimRight()}\n\n$marker'})),
    );
  });
}
