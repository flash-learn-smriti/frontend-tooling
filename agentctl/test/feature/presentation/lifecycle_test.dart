import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/presentation/feature_start.dart';
import 'package:agentctl/src/feature/presentation/lifecycle.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_board.dart';
import '../../support/fake_github.dart';
import '../../support/recording_shell.dart';

String _events(bool pass) => <Map<String, Object>>[
  <String, Object>{
    'type': 'testStart',
    'test': <String, Object>{'id': 1, 'name': 'a case', 'suiteID': 0},
  },
  if (!pass)
    <String, Object>{
      'type': 'error',
      'testID': 1,
      'error': 'Expected: 1 Actual: 2',
    },
  <String, Object>{
    'type': 'testDone',
    'testID': 1,
    'result': pass ? 'success' : 'failure',
    'hidden': false,
  },
].map(jsonEncode).join('\n');

void main() {
  late Fixture f;
  late FakeGitHub gh;

  setUp(() async {
    f = await Fixture.create();
    gh = FakeGitHub()
      ..issues[7] = const Issue(7, '', 'OPEN')
      ..issues[8] = const Issue(8, '', 'OPEN')
      ..issues[9] = const Issue(9, '', 'CLOSED');
  });
  tearDown(() => f.dispose());

  group('feature-start blockers', () {
    Future<String> worktrees() => f.git(<String>['worktree', 'list']);

    test('refuses while the issue is blocked by an open issue and creates no '
        'worktree (A24)', () async {
      gh.blockedByLinks[5] = <int>{7};
      final String before = await worktrees();

      final GateResult r = await featureStart(
        host: const MapHostEnvironment(<String, String>{
          'PATH': '/usr/bin:/bin',
        }),
        clock: const SystemClock(),
        f.ws,
        'topic',
        '5',
        '/sdk',
        (_) {},
        gh: gh,
        repoFor: repoFor,
      );

      expect(r.ok, isFalse);
      expect(r.summary, contains('feature #5 is blocked by open #7'));
      expect(r.summary, contains('FORCE=1'));
      expect(await worktrees(), before);
    });

    test('the refusal lists every open blocker (A24)', () async {
      gh.blockedByLinks[5] = <int>{7, 8, 9};

      final GateResult r = await featureStart(
        host: const MapHostEnvironment(<String, String>{
          'PATH': '/usr/bin:/bin',
        }),
        clock: const SystemClock(),
        f.ws,
        'topic',
        '5',
        '/sdk',
        (_) {},
        gh: gh,
        repoFor: repoFor,
      );

      expect(r.ok, isFalse);
      expect(r.summary, contains('#7, #8'));
      expect(r.summary, isNot(contains('#9')));
    });

    test('closed blockers do not block', () async {
      gh.blockedByLinks[5] = <int>{9};

      expect(await openBlockers(gh, 5), isEmpty);
      expect(await checkBlockers(gh, 5, force: false), isNull);
    });

    test('FORCE proceeds past open blockers and reports them (A24)', () async {
      gh.blockedByLinks[5] = <int>{7, 8};

      expect(await checkBlockers(gh, 5, force: true), isNull);
      expect(
        <int>[for (final Issue i in await openBlockers(gh, 5)) i.number],
        <int>[7, 8],
      );
    });
  });

  group('feature-start --self-hosting', () {
    const String path = 'docs/specs/selfhost/requirements.md';
    late Directory origin;
    late Workspace ws;
    late RecordingShell shell;
    bool testsPass = true;

    setUp(() async {
      testsPass = true;
      origin = Directory.systemTemp.createTempSync('agentctl_origin_');
      await f.git(<String>['init', '-q', '--bare', origin.path]);
      // ponytail: receive-pack's detached `git maintenance --auto` would race
      // the teardown's delete, so `receive.autogc` is turned off.
      await f.git(<String>[
        '-C',
        origin.path,
        'config',
        'receive.autogc',
        'false',
      ]);
      await f.git(<String>['remote', 'add', 'origin', origin.path]);
      f
        ..write('.gitignore', '.dart_tool/\ncoverage/\n')
        ..write('tool/agentctl/pubspec.yaml', 'name: agentctl\n')
        ..write(
          'tool/agentctl/templates/commit.md',
          File('templates/commit.md').readAsStringSync(),
        );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-q', '-m', 'ignore']);
      await f.git(<String>['push', '-q', 'origin', 'main:dev']);
      f
        ..write(path, '---\nstatus: Draft\n---\n# Selfhost\n')
        ..write('.dart_tool/hooks_runner/shared/x/download-1/lib.so', 'lib');
      shell = RecordingShell(passThrough: (String e, _) => e == 'git')
        ..onCall(
          (String e, List<String> a) => e == 'dart' && a.contains('test'),
          (_) {
            if (testsPass) {
              File(
                  p.join(
                    worktreePathFor(f.dir.path, 'selfhost'),
                    'tool/agentctl/coverage/lcov.info',
                  ),
                )
                ..createSync(recursive: true)
                ..writeAsStringSync(
                  'SF:lib/a.dart\n'
                  '${<String>[for (int i = 1; i <= 1000; i++) 'DA:$i,${i <= 881 ? 1 : 0}'].join('\n')}\n'
                  'end_of_record\n',
                );
            }
            return ProcResult(testsPass ? 0 : 1, _events(testsPass), '');
          },
        );
      ws = Workspace(f.dir.path, shell, files: const IoFileStore());
    });

    tearDown(() {
      origin.deleteSync(recursive: true);
      final Directory wt = Directory(worktreePathFor(f.dir.path, 'selfhost'));
      if (wt.existsSync()) {
        wt.deleteSync(recursive: true);
      }
    });

    Future<(String, String)> committed() async {
      final String sha = await f.git(<String>[
        'log',
        'feat-selfhost',
        '--format=%H',
        '-1',
        '--',
        path,
      ]);
      return (
        await f.git(<String>['show', '$sha:$path']),
        await f.git(<String>['log', '-1', '--format=%s', sha]),
      );
    }

    test(
      'writes self_hosting: true into the new requirements frontmatter (A3)',
      () async {
        final GateResult r = await featureStart(
          host: const MapHostEnvironment(<String, String>{
            'PATH': '/usr/bin:/bin',
          }),
          clock: const SystemClock(),
          ws,
          'selfhost',
          null,
          '/sdk',
          (_) {},
          repoFor: repoFor,
          selfHosting: true,
        );

        expect(r.ok, isTrue, reason: r.summary);
        final (String doc, _) = await committed();
        expect(frontmatterFlag(doc, 'self_hosting'), isTrue);
      },
    );

    test('runs pub get with the injected host PATH, SDK first', () async {
      final GateResult r = await featureStart(
        host: const MapHostEnvironment(<String, String>{
          'PATH': '/host/bin:/host/sbin',
        }),
        clock: const SystemClock(),
        ws,
        'selfhost',
        null,
        '/sdk',
        (_) {},
        repoFor: repoFor,
      );

      expect(r.ok, isTrue, reason: r.summary);
      final int i = shell.calls.indexWhere(
        ((String, List<dynamic>) c) => c.$1 == 'flutter' && c.$2.first == 'pub',
      );
      expect(shell.envs[i]['PATH'], '/sdk/bin:/host/bin:/host/sbin');
    });

    test(
      'codegen runs with the host PATH only, no env from the profile',
      () async {
        final GateResult r = await featureStart(
          host: const MapHostEnvironment(<String, String>{
            'PATH': '/usr/bin:/bin',
          }),
          clock: const SystemClock(),
          ws,
          'selfhost',
          null,
          '/sdk',
          (_) {},
          repoFor: repoFor,
        );

        expect(r.ok, isTrue, reason: r.summary);
        expect(shell.envs, isNotEmpty);
        for (final Map<String, String> env in shell.envs) {
          expect(env.keys, <String>['PATH']);
        }
      },
    );

    test('without --self-hosting writes no self_hosting key (A3)', () async {
      final GateResult r = await featureStart(
        host: const MapHostEnvironment(<String, String>{
          'PATH': '/usr/bin:/bin',
        }),
        clock: const SystemClock(),
        ws,
        'selfhost',
        null,
        '/sdk',
        (_) {},
        repoFor: repoFor,
      );

      expect(r.ok, isTrue, reason: r.summary);
      final (String doc, _) = await committed();
      expect(doc, isNot(contains('self_hosting')));
    });

    Future<void> start({bool selfHosting = true}) => featureStart(
      host: const MapHostEnvironment(<String, String>{'PATH': '/usr/bin:/bin'}),
      clock: const SystemClock(),
      ws,
      'selfhost',
      null,
      '/sdk',
      (_) {},
      repoFor: repoFor,
      selfHosting: selfHosting,
    );

    test('--self-hosting writes the measured coverage_floor into the requirements frontmatter (A10)', () async {
      await start();

      final String wt = worktreePathFor(f.dir.path, 'selfhost');
      final int i = shell.calls.indexWhere(
        ((String, List<dynamic>) c) => c.$1 == 'dart' && c.$2.contains('test'),
      );
      expect(i, isNonNegative, reason: 'no dart test run');
      expect(shell.cwds[i], p.posix.join(wt, 'tool/agentctl'));
      expect(
        shell.calls.indexWhere(
          ((String, List<dynamic>) c) =>
              c.$1 == 'flutter' && c.$2.first == 'pub',
        ),
        lessThan(i),
      );
      final (String doc, _) = await committed();
      expect(frontmatterNumber(doc, 'coverage_floor'), 88.1);
      expect(frontmatterFlag(doc, 'self_hosting'), isTrue);
    });

    test('the floor is committed as docs(selfhost): agentctl coverage floor '
        'and pushed to feat-selfhost (A10)', () async {
      await start();

      final (_, String subject) = await committed();
      expect(subject, 'docs(selfhost): agentctl coverage floor');
      expect(
        await f.git(<String>['rev-parse', 'origin/feat-selfhost']),
        await f.git(<String>['rev-parse', 'feat-selfhost']),
      );
    });

    test('a failing agentctl suite stops feature-start naming the failure and '
        'writes no floor (A10)', () async {
      testsPass = false;

      await expectLater(
        start(),
        throwsA(
          isA<GateError>().having(
            (GateError e) => e.toString(),
            'message',
            contains('agentctl coverage failed'),
          ),
        ),
      );
      final (String doc, _) = await committed();
      expect(doc, isNot(contains('coverage_floor')));
    });

    test('without --self-hosting there is no coverage run and no '
        'coverage_floor (A10)', () async {
      await start(selfHosting: false);

      expect(
        shell.calls.where(
          ((String, List<dynamic>) c) =>
              c.$1 == 'dart' && c.$2.contains('test'),
        ),
        isEmpty,
      );
      final (String doc, _) = await committed();
      expect(doc, isNot(contains('coverage_floor')));
    });

    test('the self_hosting key is in the requirements commit feature-start '
        'makes (A3)', () async {
      await featureStart(
        host: const MapHostEnvironment(<String, String>{
          'PATH': '/usr/bin:/bin',
        }),
        clock: const SystemClock(),
        ws,
        'selfhost',
        null,
        '/sdk',
        (_) {},
        repoFor: repoFor,
        selfHosting: true,
      );

      final String subjects = await f.git(<String>[
        'log',
        'feat-selfhost',
        '--format=%s',
      ]);
      expect(subjects, contains('docs(selfhost): requirements'));
      final Workspace wt = Workspace(
        worktreePathFor(f.dir.path, 'selfhost'),
        ws.shell,
        files: const IoFileStore(),
      );
      expect(
        await selfHostingAtHead(
          GitRepository(wt, InfraRetry(clock: const SystemClock())),
          'selfhost',
        ),
        isTrue,
      );
    });
  });

  group('feature-start from the issue', () {
    const String requirements = '''
---
topic: t
status: Draft
---
# T

| | |
| --- | --- |
| **GitHub issue** | [#5](u) |
| **Milestone** | — |
| **Branch** | `feat-t` |

## Overview

<!-- The problem, who has it, and why now. -->

## Functional requirements
''';
    const String brief = 'Students can browse decks.';
    const String marker = '<!-- agentctl:estimate steps=12 days=2 -->';

    void issue5({String? milestone}) {
      gh.issues[5] = Issue(
        5,
        'https://github.com/o/r/issues/5',
        'OPEN',
        body: '$brief\n\n$marker\n',
        milestone: milestone,
        milestoneNumber: milestone == null ? null : 3,
      );
      if (milestone != null) {
        gh.milestones[3] = Milestone(3, milestone);
      }
    }

    Future<String> applied({
      String? milestone = 'M1',
      List<int> forced = const <int>[],
      String doc = requirements,
    }) async {
      issue5(milestone: milestone);
      return applyStartInfo(
        doc,
        await readStartInfo(gh, 5, forcedPast: forced),
      );
    }

    test(
      'Overview holds the issue brief without the estimate marker (A25)',
      () async {
        final String out = await applied();

        expect(
          out,
          contains(
            '## Overview\n\n<!-- The problem, who has it, and why now. -->\n\n'
            '$brief\n\n## Functional requirements',
          ),
        );
        expect(out, isNot(contains('agentctl:estimate')));
      },
    );

    test('an Overview the user already filled in is left alone', () async {
      final String doc = requirements.replaceFirst(
        '<!-- The problem, who has it, and why now. -->',
        'My own text.',
      );

      final String out = await applied(doc: doc);

      expect(out, contains('My own text.'));
      expect(out, isNot(contains(brief)));
    });

    test("the Milestone row links the issue's milestone (A25)", () async {
      expect(
        await applied(),
        contains(
          '| **Milestone** | [M1](https://github.com/o/r/milestone/3) |',
        ),
      );
    });

    test(
      'the Milestone row reads a dash when the issue has no milestone (A26)',
      () async {
        final String out = await applied(milestone: null);

        expect(out, contains('| **Milestone** | — |'));
        expect(out, isNot(contains('/milestone/')));
      },
    );

    test("estimate_steps and estimate_days come from the issue's estimate "
        'marker', () async {
      final String out = await applied();

      expect(out, contains('---\ntopic: t\nstatus: Draft\n'));
      expect(out, contains('estimate_steps: 12\n'));
      expect(out, contains('estimate_days: 2\n---'));
    });

    test(
      'a forced start writes a Forced start row naming each blocker (A24)',
      () async {
        final String out = await applied(forced: <int>[7, 8]);

        expect(
          out,
          contains(
            '| **Milestone** | [M1](https://github.com/o/r/milestone/3) |\n'
            '| **Forced start** | forced past #7, #8 |\n',
          ),
        );
      },
    );

    test('startOnBoard moves the card to Draft (A25)', () async {
      final FakeBoard board = FakeBoard();

      await startOnBoard(board, 5);

      expect(board.statuses[5], BoardStatus.draft);
      expect(board.events, <String>['ensureReady', 'setStatus 5 draft']);
      await startOnBoard(null, 5);
    });
  });
}
