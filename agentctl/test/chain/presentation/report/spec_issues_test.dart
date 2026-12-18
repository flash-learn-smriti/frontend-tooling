import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/report/spec_issues.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/templates.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const Map<String, String> _kDispute = <String, String>{
  'test_file': 'test/a_test.dart',
  'case': 'a case',
  'claim': 'the claim',
  'spec_quote': 'the quote',
};
const Map<String, String> _kVerdict = <String, String>{
  'reasoning': 'the reasoning',
  'authority': 'D3',
  'instructions': 'fix it',
};

void main() {
  late RunUnit u;
  late MockGitHubRepositoryInterface github;
  late MockGitHubReporter reporter;
  late SpecIssues issues;

  setUp(() {
    u = RunUnit();
    github = MockGitHubRepositoryInterface();
    reporter = MockGitHubReporter();
    u.files.write(
      '/w/tool/agentctl/templates/spec-defect-issue.md',
      File('templates/spec-defect-issue.md').readAsStringSync(),
    );
    u.store.update((RunState s) => s.copyWith(featureIssue: 9));
    when(() => reporter.blobUrl(any())).thenAnswer(
      (Invocation i) async => 'https://blob/${i.positionalArguments.single}',
    );
    when(
      () => github.createIssue(
        title: any(named: 'title'),
        body: any(named: 'body'),
        labels: any(named: 'labels'),
        assignMe: any(named: 'assignMe'),
      ),
    ).thenAnswer(
      (_) async => right(const Issue(31, 'https://issue/31', 'OPEN')),
    );
    when(() => github.addSubIssue(any(), any()))
        .thenAnswer((_) async => right(unit));
    issues = SpecIssues(
      ctx: u.ctx,
      store: u.store,
      repo: Repo(
        u.ws,
        environment: const <String, String>{},
        git: MockGitRepositoryInterface(),
      ),
      github: github,
      reporter: reporter,
    );
  });

  Map<String, String> todayValues(String authority) {
    final Step s = u.step('01-01');
    return <String, String>{
      'step': s.id,
      'chain': u.ctx.tag,
      'topic': u.ctx.topic,
      'reasoning': 'the reasoning',
      'authority': authority,
      'instructions': 'fix it',
      'test_file': 'test/a_test.dart',
      'case': 'a case',
      'claim': 'the claim',
      'spec_quote': 'the quote',
      'step_url': 'https://blob/${s.path}',
      'plan_url': 'https://blob/${u.plan.dir}/plan.md',
      'requirements_url': 'https://blob/${u.plan.requirements}',
      'pr_url': '',
    };
  }

  String template() =>
      File('templates/spec-defect-issue.md').readAsStringSync();

  String capturedBody() =>
      verify(
            () => github.createIssue(
              title: any(named: 'title'),
              body: captureAny(named: 'body'),
              labels: any(named: 'labels'),
              assignMe: any(named: 'assignMe'),
            ),
          ).captured.single
          as String;

  test("without notAmended the body has today's sections and no "
      'Not amended line (A13)', () async {
    await issues.openSpecDefect(u.step('01-01'), _kDispute, _kVerdict);

    final String body = capturedBody();
    expect(body, Templates.fill(template(), todayValues('D3')));
    expect(body, isNot(contains('Not amended')));
  });

  test('with notAmended the body holds **Not amended:** and the reason '
      '(A13)', () async {
    await issues.openSpecDefect(
      u.step('01-01'),
      _kDispute,
      _kVerdict,
      notAmended: 'one amendment per step',
    );

    final String body = capturedBody();
    expect(
      body,
      Templates.fill(
        template(),
        todayValues('D3\n\n**Not amended:** one amendment per step'),
      ),
    );
    expect(body, contains('**Not amended:** one amendment per step'));
  });

  test('the spec-defect issue is titled and labelled as today and linked '
      'under the feature issue (A13)', () async {
    final Step s = u.step('01-01');

    await issues.openSpecDefect(s, _kDispute, _kVerdict);

    verify(
      () => github.createIssue(
        title: '[${u.ctx.topic}] Spec defect in ${s.id}: ${s.title}',
        body: any(named: 'body'),
        labels: <String>['spec-defect'],
        assignMe: true,
      ),
    ).called(1);
    verify(() => github.addSubIssue(9, 31)).called(1);
  });

  group('openAmended', () {
    const String sha = 'abc1234567890abcdef1234567890abcdef12345';

    setUp(() {
      final File file = File('templates/spec-amendment-issue.md');
      u.files.write(
        '/w/tool/agentctl/templates/spec-amendment-issue.md',
        file.existsSync() ? file.readAsStringSync() : '',
      );
      when(() => reporter.ensureLabel(any())).thenAnswer((_) async {});
    });

    Future<void> open() => issues.openAmended(
      u.step('01-01'),
      _kDispute,
      _kVerdict,
      sha: sha,
      summary: 'the summary',
    );

    test('openAmended ensures the amended label before it creates the '
        'issue (A3)', () async {
      await open();

      verifyInOrder(<Future<void> Function()>[
        () => reporter.ensureLabel('amended'),
        () => github.createIssue(
          title: any(named: 'title'),
          body: any(named: 'body'),
          labels: any(named: 'labels'),
          assignMe: any(named: 'assignMe'),
        ),
      ]);
    });

    test('the amended issue is titled Spec amended and labelled spec-defect '
        'and amended (A3)', () async {
      final Step s = u.step('01-01');

      await open();

      verify(
        () => github.createIssue(
          title: '[${u.ctx.topic}] Spec amended in ${s.id}: ${s.title}',
          body: any(named: 'body'),
          labels: <String>['spec-defect', 'amended'],
          assignMe: true,
        ),
      ).called(1);
    });

    test('its body holds the full sha, the summary, the claim and the '
        'reasoning (A3)', () async {
      await open();

      final String body = capturedBody();
      expect(body, contains(sha));
      expect(body, contains('the summary'));
      expect(body, contains('the claim'));
      expect(body, contains('the reasoning'));
    });

    test('it is a sub-issue of the feature issue, and of none without one '
        '(A3)', () async {
      await open();
      verify(() => github.addSubIssue(9, 31)).called(1);

      u.store.update((RunState s) => s.copyWith(featureIssue: null));
      await open();
      verifyNever(() => github.addSubIssue(any(), any()));
    });
  });
}
