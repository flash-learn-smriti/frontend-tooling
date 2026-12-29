import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/agents/plan_amender.dart';
import 'package:agentctl/src/plan/domain/entities/amendment.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show CommitScope;
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kDir = 'docs/specs/topic/chains/01-first';
const Map<String, String> _kDispute = <String, String>{
  'claim': 'the case name is wrong',
};
const Map<String, String> _kVerdict = <String, String>{
  'verdict': 'spec_wrong',
  'reasoning': 'the step lies',
};

AgentOutcome _outcome(Map<String, Object?> structured) =>
    AgentOutcome(sessionId: 's', subtype: 'success', structured: structured);

String _json(Object value) => const JsonEncoder.withIndent('  ').convert(value);

void main() {
  late RunUnit u;
  late MockAgentLauncher agents;
  late PlanAmender amender;
  late List<String> keys;
  late List<String> roleNames;
  late List<String> briefs;
  late AgentOutcome answer;

  late MockCommitter committer;
  late MockPlanChecker checker;
  late MockDependencies dependencies;
  late List<String> events;
  late bool pubAddFails;
  late List<Map<Symbol, Object?>> commitArgs;

  setUpAll(() {
    registerFallbackValue(roles['implementer']);
    registerFallbackValue(CommitScope(allowed: (_) => true));
  });

  setUp(() {
    Step step(String id) => Step.parse('$_kDir/$id-first.md', stepFile(id: id));
    u = RunUnit(
      plan: Plan(
        'topic',
        'docs/specs/topic',
        <Chain>[
          Chain(1, _kDir, <Step>[step('01-01'), step('01-02'), step('01-03')]),
        ],
        <String>{},
        <String>[],
        format: 2,
      ),
    );
    for (final String id in <String>['01-01', '01-02', '01-03']) {
      u.seed(u.step(id));
    }
    agents = MockAgentLauncher();
    keys = <String>[];
    roleNames = <String>[];
    briefs = <String>[];
    answer = _outcome(const <String, Object?>{
      'status': 'cannot_amend',
      'summary': 'x',
    });
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    ).thenAnswer((Invocation i) async {
      keys.add(i.namedArguments[#key]! as String);
      roleNames.add((i.namedArguments[#role]! as Role).name);
      briefs.add(i.namedArguments[#brief]! as String);
      return answer;
    });
    u.files
      ..write('/w/docs/specs/topic/plan.md', kPlan2)
      ..write('/w/docs/specs/topic/requirements.md', '# r\n');
    committer = MockCommitter();
    checker = MockPlanChecker();
    dependencies = MockDependencies();
    events = <String>[];
    pubAddFails = false;
    when(() => dependencies.resolve(any())).thenAnswer((_) async {
      events.add('resolve');
    });
    u.files
      ..write('/w/packages/demo/pubspec.yaml', 'name: demo\nversion: 0.1.0\n')
      ..write('/w/pubspec.lock', '# lock\n');
    u.shell.onCall((String e, List<String> a) => a.first == 'pub', (
      List<String> a,
    ) {
      events.add('pub ${a.skip(1).join(' ')}');
      return pubAddFails
          ? const ProcResult(1, '', 'version solving failed')
          : const ProcResult(0, '', '');
    });
    commitArgs = <Map<Symbol, Object?>>[];
    when(() => checker.issues()).thenAnswer((_) async => <String>[]);
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        body: any(named: 'body'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((Invocation i) async {
      events.add('commit');
      commitArgs.add(Map<Symbol, Object?>.of(i.namedArguments));
      return 'abc12345deadbeef';
    });
    amender = PlanAmender(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      agents: agents,
      committer: committer,
      checker: checker,
      dependencies: dependencies,
      infra: InfraRetry(clock: u.clock),
      host: const MapHostEnvironment(<String, String>{'PATH': '/usr/bin:/bin'}),
    );
  });

  Future<void> propose({String phase = 'green'}) async {
    await amender.propose(u.step('01-02'), _kDispute, _kVerdict, phase: phase);
  }

  test('propose launches the plan-amender once with key '
      '01-02/<phase>/amend, for green and for check (A1)', () async {
    await propose();
    expect(keys, <String>['01-02/green/amend']);
    expect(roleNames, <String>['plan-amender']);

    await propose(phase: 'check');
    expect(keys, <String>['01-02/green/amend', '01-02/check/amend']);
  });

  test('the brief holds the dispute and the ruling as JSON and the '
      '40-line limit (A1)', () async {
    await propose();

    expect(briefs.single, contains(_json(_kDispute)));
    expect(briefs.single, contains(_json(_kVerdict)));
    expect(briefs.single, contains('at most 40 changed lines in all'));
  });

  test("the brief holds the disputed step's context and every later step "
      'file, no earlier one (A1)', () async {
    await propose();

    final String brief = briefs.single;
    expect(brief, contains('title: Step 01-02'));
    expect(brief, contains('$_kDir/01-03-first.md'));
    expect(brief, contains('title: Step 01-03'));
    expect(brief, isNot(contains('title: Step 01-01')));
    expect(brief, isNot(contains('$_kDir/01-01-first.md')));
  });

  test('a cannot_amend result is refused with its summary (A12)', () async {
    answer = _outcome(const <String, Object?>{
      'status': 'cannot_amend',
      'summary': 'needs a Decision',
    });

    final Either<String, Amendment> r = await amender.propose(
      u.step('01-02'),
      _kDispute,
      _kVerdict,
      phase: 'green',
    );

    expect(
      r.getLeft().toNullable(),
      'the plan-amender could not amend the step: needs a Decision',
    );
  });

  test('an amended result is the parsed amendment (A12)', () async {
    answer = _outcome(const <String, Object?>{
      'status': 'amended',
      'summary': 'fixed it',
      'edits': <Map<String, String>>[
        <String, String>{'path': 'a.md', 'content': 'A'},
        <String, String>{'path': 'b.md', 'content': 'B'},
      ],
    });

    final Either<String, Amendment> r = await amender.propose(
      u.step('01-02'),
      _kDispute,
      _kVerdict,
      phase: 'green',
    );

    final Amendment a = r.getRight().toNullable()!;
    expect(a.summary, 'fixed it');
    expect(a.edits.keys, orderedEquals(<dynamic>['a.md', 'b.md']));
    expect(a.edits.values, orderedEquals(<dynamic>['A', 'B']));
  });

  group('apply', () {
    const String path = '$_kDir/01-02-first.md';
    const String third = '$_kDir/01-03-first.md';
    final String original = stepFile(id: '01-02');
    final String valid = original.replaceFirst(
      '- A thing.',
      '- Another thing.',
    );
    final String breaking = valid.replaceFirst(
      '[packages/demo/lib/demo.dart]',
      '[packages/demo/lib/other.dart]',
    );

    Future<Either<String, String>> apply(String content) => amender.apply(
      u.step('01-02'),
      Amendment(summary: 'fixed it', edits: <String, String>{path: content}),
    );

    test('an edit breaking a limit is refused with its issues and nothing '
        'is written (A6)', () async {
      final Either<String, String> r = await apply(breaking);

      expect(
        r.getLeft().toNullable(),
        '$path: amends files: beyond new entries',
      );
      expect(u.ws.read(path), original);
      verifyNever(() => checker.issues());
      expect(commitArgs, isEmpty);
    });

    test('a valid edit is written, plan-checked once and committed as amend '
        'with only its files (A2)', () async {
      String? onDisk;
      when(() => checker.issues()).thenAnswer((_) async {
        onDisk = u.ws.read(path);
        return <String>[];
      });

      final Either<String, String> r = await apply(valid);

      expect(r.isRight(), isTrue);
      expect(onDisk, valid);
      verify(() => checker.issues()).called(1);
      final Map<Symbol, Object?> c = commitArgs.single;
      expect(c[#subject], 'docs(topic): 01-02 amend the spec');
      expect(c[#trailers], containsPair('Phase', 'amend'));
      expect(c[#trailers], containsPair('Step', '01-02'));
      final CommitScope scope = c[#scope]! as CommitScope;
      expect(scope.allowed(path), isTrue);
      expect(scope.allowed(third), isFalse);
      expect(scope.include!(const Change('M', path)), isTrue);
      expect(scope.include!(const Change('M', third)), isFalse);
    });

    test("the amend commit's body is the summary and the result is its sha "
        '(A2)', () async {
      final Either<String, String> r = await apply(valid);

      expect(commitArgs.single[#body], 'fixed it');
      expect(r.getRight().toNullable(), 'abc12345deadbeef');
    });

    test("the run state's plan and chain hold the amended step after the "
        'commit (A2)', () async {
      await apply(valid);

      final RunState run = u.store.value;
      expect(
        run.plan!.chain(1).steps.firstWhere((Step s) => s.id == '01-02').body,
        contains('Another thing.'),
      );
      expect(
        run.chain!.steps.firstWhere((Step s) => s.id == '01-02').body,
        contains('Another thing.'),
      );
    });

    test('a failed plan-check writes every edited file back, commits '
        'nothing and is refused (A11)', () async {
      final String thirdOld = u.ws.read(third);
      final String thirdNew = thirdOld.replaceFirst(
        '- A thing.',
        '- Third thing.',
      );
      when(() => checker.issues()).thenAnswer((_) async => <String>['bad']);

      final Either<String, String> r = await amender.apply(
        u.step('01-02'),
        Amendment(
          summary: 's',
          edits: <String, String>{path: valid, third: thirdNew},
        ),
      );

      expect(
        r.getLeft().toNullable(),
        'plan-check failed after the amendment: bad',
      );
      expect(u.ws.read(path), original);
      expect(u.ws.read(third), thirdOld);
      expect(commitArgs, isEmpty);
    });

    test(
      'the plan-check refusal names at most five of its issues (A11)',
      () async {
        when(
          () => checker.issues(),
        ).thenAnswer((_) async => <String>[for (int i = 1; i <= 7; i++) 'i$i']);

        final Either<String, String> r = await apply(valid);

        expect(r.getLeft().toNullable(), endsWith('i1; i2; i3; i4; i5'));
      },
    );

    group('an amendment adding a dep', () {
      final String withDep = stepFile(
        id: '01-02',
        extra: 'deps:\n  add: ["collection:^1.19.0"]\n',
      );

      test("an added dep runs pub add for just that entry in the step's "
          'package (A15)', () async {
        await apply(withDep);

        expect(
          <String>[
            for (final (String exe, List<dynamic> args) in u.shell.calls)
              '$exe ${args.join(' ')}',
          ],
          <String>['dart pub add collection:^1.19.0'],
        );
        expect(u.shell.cwds, <String>['/w/packages/demo']);
      });

      test('dependencies resolve and a deps commit stages only the pubspecs '
          'before the amend commit (A15)', () async {
        final Either<String, String> r = await apply(withDep);

        expect(r.isRight(), isTrue);
        expect(events, <String>[
          'pub add collection:^1.19.0',
          'resolve',
          'commit',
          'commit',
        ]);
        verify(() => dependencies.resolve('01-02 amend')).called(1);
        expect(commitArgs, hasLength(2));
        final Map<Symbol, Object?> deps = commitArgs.first;
        expect(deps[#subject], 'build(demo): 01-02 amended deps');
        expect(deps[#trailers], containsPair('Phase', 'deps'));
        expect(deps[#trailers], containsPair('Step', '01-02'));
        final CommitScope scope = deps[#scope]! as CommitScope;
        expect(scope.allowed('pubspec.lock'), isTrue);
        expect(scope.allowed('packages/demo/pubspec.yaml'), isTrue);
        expect(scope.allowed(path), isFalse);
        expect(scope.allowed('packages/other/pubspec.yaml'), isFalse);
        expect(scope.include!(const Change('M', 'pubspec.lock')), isTrue);
        expect(
          scope.include!(const Change('M', 'packages/demo/pubspec.yaml')),
          isTrue,
        );
        expect(scope.include!(const Change('M', path)), isFalse);
        final Map<Symbol, Object?> amend = commitArgs.last;
        expect(amend[#subject], 'docs(topic): 01-02 amend the spec');
        expect(amend[#trailers], containsPair('Phase', 'amend'));
      });

      test('an edit adding no dep runs no pub and makes only the amend '
          'commit (A15)', () async {
        await apply(valid);

        expect(u.shell.calls, isEmpty);
        verifyNever(() => dependencies.resolve(any()));
        expect(commitArgs, hasLength(1));
        expect(
          commitArgs.single[#subject],
          'docs(topic): 01-02 amend the spec',
        );
      });

      test('a failing pub add writes the step file back, commits nothing '
          'and is refused (A15)', () async {
        pubAddFails = true;

        final Either<String, String> r = await apply(withDep);

        expect(
          r.getLeft().toNullable(),
          startsWith('the amended deps: could not be applied: '),
        );
        expect(u.ws.read(path), original);
        expect(commitArgs, isEmpty);
        verifyNever(() => dependencies.resolve(any()));
      });
    });
  });

  group('isScopeOnly', () {
    const String path = '$_kDir/01-02-first.md';
    final String original = stepFile(id: '01-02');

    bool scopeOnly(Map<String, String> edits) => amender.isScopeOnly(
      u.step('01-02'),
      Amendment(summary: 's', edits: edits),
    );

    test('widening files: of the disputed step is scope-only', () {
      final String widened = original.replaceFirst(
        '[packages/demo/lib/demo.dart]',
        '[packages/demo/lib/demo.dart, packages/demo/lib/more.dart]',
      );

      expect(scopeOnly(<String, String>{path: widened}), isTrue);
    });

    test('a body edit is not scope-only', () {
      final String reworded = original.replaceFirst(
        '- A thing.',
        '- Another thing.',
      );

      expect(scopeOnly(<String, String>{path: reworded}), isFalse);
    });

    test('an edit of a file outside the step set is not scope-only', () {
      expect(scopeOnly(<String, String>{'docs/other.md': original}), isFalse);
    });

    test('every edited step must be scope-only', () {
      const String third = '$_kDir/01-03-first.md';
      final String widened = original.replaceFirst(
        '[packages/demo/lib/demo.dart]',
        '[packages/demo/lib/demo.dart, packages/demo/lib/more.dart]',
      );
      final String thirdReworded = u.ws
          .read(third)
          .replaceFirst('- A thing.', '- Third thing.');

      expect(
        scopeOnly(<String, String>{path: widened, third: thirdReworded}),
        isFalse,
      );
    });
  });
}
