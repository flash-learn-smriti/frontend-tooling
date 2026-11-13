import 'dart:convert';

import 'package:fpdart/fpdart.dart';

import '../../../core/failure.dart';
import '../../../workspace/domain/retry.dart';
import '../../../workspace/domain/workspace.dart';
import '../../domain/entities/github_entities.dart';
import '../datasources/gh_command.dart';
import '../models/issue_dto.dart';
import '../models/milestone_dto.dart';

typedef _Gh = Future<Either<Failure, String>> Function(List<String> args);

/// The issue, milestone, label and link half of the `gh` calls.
class GitHubIssues {
  GitHubIssues(this.ws, this.retry);

  final Workspace ws;
  final InfraRetry retry;

  Future<Either<Failure, String>> _gh(List<String> args, {String? input}) =>
      ghCommand(
        ws.shell,
        ws.root,
        args,
        input: input,
        retry: retry,
        files: ws.files,
      );

  /// One try, for a call inside a [retry] of its own.
  Future<Either<Failure, String>> _once(List<String> args) =>
      ghCommand(ws.shell, ws.root, args, files: ws.files);

  Future<Either<Failure, Unit>> _unit(
    List<String> args, {
    String? input,
  }) async => (await _gh(args, input: input)).map((_) => unit);

  List<Map<String, Object?>> _list(String out) =>
      (jsonDecode(out) as List).cast<Map<String, Object?>>();

  Issue _issue(Map<String, Object?> j) => IssueDto.fromJson(j).toEntity();

  Milestone _milestone(Map<String, Object?> j) =>
      MilestoneDto.fromJson(j).toEntity();

  Future<Either<Failure, Issue?>> findIssue(String titlePrefix) =>
      _findIssue(_gh, titlePrefix);

  Future<Either<Failure, Issue?>> _findIssue(
    _Gh run,
    String titlePrefix,
  ) async =>
      (await run([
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
      ])).map((out) {
        for (final j in _list(out)) {
          if ('${j['title']}'.startsWith(titlePrefix)) {
            return Issue(
              (j['number']! as num).toInt(),
              '${j['url']}',
              '${j['state']}',
            );
          }
        }
        return null;
      });

  Future<Either<Failure, Issue>> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  }) {
    var tried = false;
    return retry.runEither<Issue>('gh issue create', () async {
      if (tried) {
        final made = await _findIssue(_once, title);
        final failure = made.match((f) => f, (_) => null);
        if (failure != null) return left(failure);
        final found = made.getOrElse((_) => null);
        if (found != null) return right(found);
      }
      tried = true;
      final url = await ghCommand(
        ws.shell,
        ws.root,
        [
          'issue',
          'create',
          '--title',
          title,
          '--body-file',
          '@INPUT',
          for (final l in labels) ...['--label', l],
          if (assignMe) ...['--assignee', '@me'],
        ],
        input: body,
        files: ws.files,
      );
      return url.map((u) => Issue(int.parse(u.split('/').last), u, 'OPEN'));
    });
  }

  /// `YYYY-MM-DDT00:00:00Z`, the only shape GitHub accepts for `due_on`.
  String _dueOn(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}T00:00:00Z';

  static const _issueFields = 'number,url,state,title,body,milestone';

  Future<Either<Failure, Issue>> issue(int number) async =>
      (await _gh(['issue', 'view', '$number', '--json', _issueFields]))
          .map((out) => _issue(jsonDecode(out) as Map<String, Object?>));

  Future<Either<Failure, Unit>> editIssue(int number, {required String body}) =>
      _unit(['issue', 'edit', '$number', '--body-file', '@INPUT'], input: body);

  Future<Either<Failure, Milestone?>> findMilestone(String title) async =>
      (await _gh([
        'api',
        'repos/{owner}/{repo}/milestones?state=all&per_page=100',
      ])).map((out) {
        for (final j in _list(out)) {
          if (j['title'] == title) return _milestone(j);
        }
        return null;
      });

  Future<Either<Failure, Milestone>> createMilestone(
    String title, {
    String description = '',
    DateTime? dueOn,
  }) async => (await _gh([
    'api',
    '-X',
    'POST',
    'repos/{owner}/{repo}/milestones',
    '-f',
    'title=$title',
    '-f',
    'description=$description',
    if (dueOn != null) ...['-f', 'due_on=${_dueOn(dueOn)}'],
  ])).map((out) => _milestone(jsonDecode(out) as Map<String, Object?>));

  Future<Either<Failure, Unit>> updateMilestone(
    int number, {
    String? description,
    DateTime? dueOn,
  }) async {
    if (description == null && dueOn == null) return right(unit);
    return _unit([
      'api',
      '-X',
      'PATCH',
      'repos/{owner}/{repo}/milestones/$number',
      if (description != null) ...['-f', 'description=$description'],
      if (dueOn != null) ...['-f', 'due_on=${_dueOn(dueOn)}'],
    ]);
  }

  Future<Either<Failure, List<Issue>>> milestoneIssues(String title) async =>
      (await _gh([
        'issue',
        'list',
        '--milestone',
        title,
        '--state',
        'all',
        '--json',
        _issueFields,
        '--limit',
        '200',
      ])).map((out) => [for (final j in _list(out)) _issue(j)]);

  Future<Either<Failure, Unit>> closeMilestone(int number) => _unit([
    'api',
    '-X',
    'PATCH',
    'repos/{owner}/{repo}/milestones/$number',
    '-f',
    'state=closed',
  ]);

  Future<Either<Failure, Unit>> setMilestone(int issueOrPr, int milestone) =>
      _unit([
        'api',
        '-X',
        'PATCH',
        'repos/{owner}/{repo}/issues/$issueOrPr',
        '-F',
        'milestone=$milestone',
      ]);

  Future<Either<Failure, List<Issue>>> blockedBy(int issue) async => (await _gh(
    ['api', 'repos/{owner}/{repo}/issues/$issue/dependencies/blocked_by'],
  )).map((out) => [for (final j in _list(out)) _issue(j)]);

  Future<Either<Failure, Unit>> addBlockedBy(int issue, int blocker) async {
    final current = await blockedBy(issue);
    final failure = current.match((f) => f, (_) => null);
    if (failure != null) return left(failure);
    if (current.getOrElse((_) => const []).any((b) => b.number == blocker)) {
      return right(unit);
    }
    final id = await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$blocker',
      '--jq',
      '.id',
    ]);
    return id.match(
      left,
      (id) => _unit([
        'api',
        '-X',
        'POST',
        'repos/{owner}/{repo}/issues/$issue/dependencies/blocked_by',
        '-F',
        'issue_id=$id',
      ]),
    );
  }

  Future<Either<Failure, Unit>> addSubIssue(int parent, int child) async {
    final out = await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$parent/sub_issues',
    ]);
    final failure = out.match((f) => f, (_) => null);
    if (failure != null) return left(failure);
    if (_list(out.getOrElse((_) => '')).any((j) => j['number'] == child)) {
      return right(unit);
    }
    final id = await _gh([
      'api',
      'repos/{owner}/{repo}/issues/$child',
      '--jq',
      '.id',
    ]);
    return id.match(
      left,
      (id) => _unit([
        'api',
        'repos/{owner}/{repo}/issues/$parent/sub_issues',
        '--method',
        'POST',
        '-F',
        'sub_issue_id=$id',
      ]),
    );
  }

  Future<Either<Failure, Unit>> closeIssue(int number, {String? comment}) =>
      _unit([
        'issue',
        'close',
        '$number',
        if (comment != null) ...['--comment', comment],
      ]);

  Future<Either<Failure, Unit>> ensureLabel(
    String name,
    String color,
    String description,
  ) => _unit([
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
