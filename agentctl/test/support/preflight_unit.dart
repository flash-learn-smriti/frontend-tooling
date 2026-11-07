import 'dart:io';

import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/chain/presentation/run/preflight.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/github/domain/repositories/board_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../_fixture.dart';
import 'fake_board.dart';
import 'fake_github.dart';
import 'mocks.dart';
import 'run_unit.dart';

/// The shared setup of the Preflight unit tests: [Preflight] over a [RunUnit],
/// git-facing collaborators mocked and a plan of [chains] chains seeded in
/// memory.
class PreflightUnit {
  PreflightUnit({
    int chainNumber = 1,
    bool selfHosting = false,
    bool retry = false,
    GateOverride? gateOverride,
    TrustedRoot? root,
    BoardRepositoryInterface? board,
    int chains = 1,
  }) : this._(
         board ?? FakeBoard(),
         chainNumber: chainNumber,
         selfHosting: selfHosting,
         retry: retry,
         gateOverride: gateOverride,
         root: root,
         chains: chains,
       );

  PreflightUnit._(
    this.board, {
    required int chainNumber,
    required bool selfHosting,
    required bool retry,
    required GateOverride? gateOverride,
    required TrustedRoot? root,
    required int chains,
  }) : u = _unit(
         chainNumber: chainNumber,
         selfHosting: selfHosting,
         retry: retry,
         gateOverride: gateOverride,
         root: root,
         board: board,
         chains: chains,
       ) {
    when(() => repo.gitRepository).thenReturn(git);
    when(() => reporter.renderBody(any())).thenAnswer((_) async => 'body');
    seedFiles(chains, selfHosting);
    preflight = Preflight(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      git: git,
      repo: repo,
      github: github,
      support: RunSupport(
        ctx: u.ctx,
        store: u.store,
        ws: u.ws,
        paths: u.paths,
        repo: repo,
        infra: InfraRetry(clock: u.clock),
        status: u.status,
        clock: u.clock,
      ),
      committer: committer,
      dependencies: dependencies,
      reporter: reporter,
      configFiles: IoConfigFiles(u.files),
    );
  }

  final RunUnit u;
  final BoardRepositoryInterface board;
  final git = MockGitRepositoryInterface();
  final repo = MockRepo();
  final committer = MockCommitter();
  final dependencies = MockDependencies();
  final reporter = MockGitHubReporter();
  final github = FakeGitHub();
  late final Preflight preflight;

  static String _dir(int n) => 'docs/specs/topic/chains/0$n-first';

  static String _id(int n, int s) => '0$n-0$s';

  static RunUnit _unit({
    required int chainNumber,
    required bool selfHosting,
    required bool retry,
    required GateOverride? gateOverride,
    required TrustedRoot? root,
    required BoardRepositoryInterface board,
    required int chains,
  }) => RunUnit(
    plan: Plan(
      'topic',
      'docs/specs/topic',
      [
        for (var n = 1; n <= chains; n++)
          Chain(n, _dir(n), [
            for (var s = 1; s <= 2; s++)
              Step.parse(
                '${_dir(n)}/${_id(n, s)}-first.md',
                stepFile(id: _id(n, s)),
              ),
          ]),
      ],
      {},
      [],
      format: 2,
    ),
    chainNumber: chainNumber,
    selfHosting: selfHosting,
    retry: retry,
    gateOverride: gateOverride,
    root: root,
    board: board,
  );

  /// The workspace files [Preflight] loads its plan from.
  void seedFiles(int chains, bool selfHosting) {
    u.files
      ..write(
        '/w/docs/specs/topic/requirements.md',
        '---\nself_hosting: $selfHosting\n---\n# Topic\n\n| | |\n| --- | --- |\n'
            '| **GitHub issue** | [#7](https://github.com/o/r/issues/7) |\n',
      )
      ..write('/w/docs/specs/topic/plan.md', plan2)
      ..write('/w/packages/demo/pubspec.yaml', 'name: demo\nversion: 0.1.0\n')
      ..write('/w/packages/demo/lib/demo.dart', '')
      ..write(
        '/w/tool/agentctl/config.yaml',
        File('config.yaml').readAsStringSync(),
      );
    for (var n = 1; n <= chains; n++) {
      for (var s = 1; s <= 2; s++) {
        u.files.write(
          '/w/${_dir(n)}/${_id(n, s)}-first.md',
          stepFile(id: _id(n, s)),
        );
      }
    }
  }

  /// Stubs the path every case takes but the one it breaks.
  void happy() {
    when(() => git.branch()).thenAnswer((_) async => right('feat-topic'));
    when(() => repo.pending()).thenAnswer((_) async => []);
    when(() => git.mergeBase(any(), any()))
        .thenAnswer((_) async => right('base'));
    when(() => git.showFile(any(), any())).thenAnswer((_) async => right(null));
    when(() => git.run(any(that: contains('rev-parse'))))
        .thenAnswer((_) async => right(const ProcResult(1, '', '')));
    when(() => git.out(any(that: contains('merge-base'))))
        .thenAnswer((_) async => right('base'));
    when(() => git.out(any(that: contains('ls-tree'))))
        .thenAnswer((_) async => right('tree'));
    when(() => git.out(any(that: contains('switch'))))
        .thenAnswer((_) async => right(''));
    when(() => git.branchExists(any())).thenAnswer((_) async => right(false));
    when(() => repo.fetch()).thenAnswer((_) async {});
    when(() => repo.remoteBranchExists(any())).thenAnswer((_) async => false);
    when(() => repo.isAncestor(any(), any())).thenAnswer((_) async => true);
    when(() => repo.push(any())).thenAnswer((_) async {});
    when(() => committer.refreshCommits()).thenAnswer((_) async {
      u.commit('abcdef01', '', 'start');
    });
    when(() => dependencies.resolve(any())).thenAnswer((_) async {});
  }

  /// Answers the git reads a halt record is taken from as at [head].
  void answerGit(String head) {
    when(() => git.head()).thenAnswer((_) async => right(head));
    for (final cmd in ['status', 'diff', 'ls-files']) {
      when(() => git.run(any(that: contains(cmd))))
          .thenAnswer((_) async => right(const ProcResult(0, '', '')));
    }
  }

  /// Saves a halt of unit 01-01/red as the repository stands now.
  Future<void> saveHalt({bool exhausted = false}) async {
    answerGit('h1');
    final state = await HaltState.read(
      u.ws,
      repo,
      u.store.value.chain!,
      '01-01/red',
    );
    HaltRecord(
      key: '01-01/red',
      where: '01-01/red',
      reason: 'because',
      exhausted: exhausted,
      overridable: true,
      head: state.head,
      tree: state.tree,
      plan: state.plan,
      report: 'the halt report',
    ).save(u.paths.halt('01'), files: u.files);
  }
}
