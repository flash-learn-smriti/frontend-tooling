import 'dart:convert';

import 'package:agentctl/src/github/data/models/issue_dto.dart';
import 'package:agentctl/src/github/data/models/milestone_dto.dart';
import 'package:agentctl/src/github/data/models/pull_request_dto.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:test/test.dart';

Map<String, Object?> _json(String source) =>
    jsonDecode(source) as Map<String, Object?>;

// lint-allow: smriti/test-mirror — GitHub DTO to entity mapping across three models
void main() {
  test("a gh pr list row maps to today's PullRequest fields (A3)", () {
    final PullRequest pr = PullRequestDto.fromJson(
      _json('''
{"number": 7, "url": "https://github.com/o/r/pull/7", "state": "OPEN",
 "isDraft": true, "baseRefName": "main", "headRefName": "feat-x",
 "headRefOid": "abc123", "body": "Closes #3",
 "closingIssuesReferences": []}'''),
    ).toEntity();
    expect(pr.number, 7);
    expect(pr.url, 'https://github.com/o/r/pull/7');
    expect(pr.state, 'OPEN');
    expect(pr.isDraft, isTrue);
    expect(pr.base, 'main');
    expect(pr.head, 'feat-x');
    expect(pr.headOid, 'abc123');
    expect(pr.body, 'Closes #3');
    expect(pr.ready, isFalse);
  });

  test('closingIssuesReferences map to the linked issue numbers (A3)', () {
    final PullRequest pr = PullRequestDto.fromJson(
      _json('''
{"number": 7, "url": "u", "state": "OPEN",
 "closingIssuesReferences": [{"number": 3}, {"number": 12}]}'''),
    ).toEntity();
    expect(pr.linkedIssues, <int>[3, 12]);
  });

  test("a REST issue's lower-case state is upper-cased (A3)", () {
    final Issue issue = IssueDto.fromJson(
      _json('''
{"number": 4, "html_url": "https://github.com/o/r/issues/4",
 "state": "closed", "title": "T", "body": "B"}'''),
    ).toEntity();
    expect(issue.state, 'CLOSED');
    expect(issue.url, 'https://github.com/o/r/issues/4');
    expect(issue.open, isFalse);
  });

  test('a gh issue row with a milestone maps title, body, milestone title '
      'and number', () {
    final Issue issue = IssueDto.fromJson(
      _json('''
{"number": 5, "url": "https://github.com/o/r/issues/5", "state": "OPEN",
 "title": "Fix it", "body": "Details",
 "milestone": {"title": "M1", "number": 2}}'''),
    ).toEntity();
    expect(issue.number, 5);
    expect(issue.url, 'https://github.com/o/r/issues/5');
    expect(issue.state, 'OPEN');
    expect(issue.title, 'Fix it');
    expect(issue.body, 'Details');
    expect(issue.milestone, 'M1');
    expect(issue.milestoneNumber, 2);
  });

  test('an issue without a milestone maps to null milestone fields', () {
    final Issue issue = IssueDto.fromJson(
      _json('''
{"number": 5, "url": "u", "state": "OPEN", "title": "t", "body": "b",
 "milestone": null}'''),
    ).toEntity();
    expect(issue.milestone, isNull);
    expect(issue.milestoneNumber, isNull);
  });

  test('a REST milestone maps number, title, description, open and the due '
      'date at midnight UTC', () {
    final Milestone milestone = MilestoneDto.fromJson(
      _json('''
{"number": 2, "title": "M1", "description": "First", "state": "open",
 "due_on": "2026-11-05T00:00:00Z"}'''),
    ).toEntity();
    expect(milestone.number, 2);
    expect(milestone.title, 'M1');
    expect(milestone.description, 'First');
    expect(milestone.open, isTrue);
    expect(milestone.dueOn, DateTime.utc(2026, 11, 5));
  });
}
