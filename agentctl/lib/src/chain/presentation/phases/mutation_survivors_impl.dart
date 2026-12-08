import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/presentation/phases/mutation_phase.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/gates/domain/mutation_hunks.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

@LazySingleton(scope: 'run')
class StepLibDiff {
  StepLibDiff({required this.git, required this.tag});

  @factoryMethod
  factory StepLibDiff.of(GitRepositoryInterface git, RunContext ctx) =>
      StepLibDiff(git: git, tag: ctx.tag);

  final GitRepositoryInterface git;
  final String tag;

  Future<List<MutationHunk>> hunks(String stepId) async {
    final List<TrailerCommit> all = await git.commitsOn('HEAD').orThrow();
    final StringBuffer diff = StringBuffer();
    for (final TrailerCommit c in all) {
      if (c.chain != tag || c.step != stepId) {
        continue;
      }
      diff.writeln(
        await git.out(<String>['diff', '${c.sha}^', c.sha]).orThrow(),
      );
    }
    return mutationHunks(diff.toString());
  }
}

@LazySingleton(as: MutationSurvivors, scope: 'run')
class GateMutationSurvivors implements MutationSurvivors {
  GateMutationSurvivors({required this.diff, required this.gate});

  final StepLibDiff diff;
  final MutationGate gate;

  @override
  Future<MutationScan> survivors(Step s, {required int cap}) async {
    final Stopwatch clock = Stopwatch()..start();
    final List<MutationHunk> all = await diff.hunks(s.id);
    final List<MutationHunk> hunks = all.take(cap).toList();
    final List<MutationHunk> survived = <MutationHunk>[];
    int unverified = 0;
    for (final MutationHunk h in hunks) {
      try {
        if (await gate.check(h, testFiles: _testFilesFor(s, h)) ==
            MutantVerdict.survived) {
          survived.add(h);
        }
      } on HunkRevertException {
        unverified++;
      }
    }
    return MutationScan(
      tried: hunks.length - unverified,
      dropped: all.length - hunks.length + unverified,
      survivors: survived,
      seconds: clock.elapsed.inSeconds,
    );
  }

  List<String> _testFilesFor(Step s, MutationHunk h) {
    final String package = h.file.split('/').take(2).join('/');
    return <String>[
      for (final TestSpec t in s.tests)
        if (t.file.startsWith('$package/'))
          p.posix.relative(t.file, from: package),
    ];
  }
}
