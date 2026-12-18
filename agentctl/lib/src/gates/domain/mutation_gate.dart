import 'package:agentctl/src/gates/domain/mutation_hunks.dart';

class HunkRevertException implements Exception {
  HunkRevertException(this.message);

  final String message;

  @override
  String toString() => 'hunk revert failed: $message';
}

enum MutantVerdict { survived, killed, unbuildable }

enum TestFailureKind { assertion, compile }

class StepTestResult {
  const StepTestResult.passed() : failure = null;
  const StepTestResult.failed(TestFailureKind this.failure);

  final TestFailureKind? failure;

  bool get passes => failure == null;
}

abstract interface class ScratchTree {
  String get path;
  String get hash;
  Future<void> dispose();
}

abstract interface class HunkReverter {
  Future<ScratchTree> revert(MutationHunk hunk);
}

abstract interface class StepTestRunner {
  Future<StepTestResult> run(String treePath, List<String> testFiles);
}

class MutationGate {
  MutationGate({required this.reverter, required this.runner});

  final HunkReverter reverter;
  final StepTestRunner runner;

  final Map<String, MutantVerdict> _cache = <String, MutantVerdict>{};

  Future<MutantVerdict> check(
    MutationHunk hunk, {
    required List<String> testFiles,
  }) async {
    if (testFiles.isEmpty) {
      return MutantVerdict.survived;
    }
    final ScratchTree tree = await reverter.revert(hunk);
    try {
      final String key = '${tree.hash}\u0000${testFiles.join('\u0000')}';
      final MutantVerdict? cached = _cache[key];
      if (cached != null) {
        return cached;
      }
      final StepTestResult result = await runner.run(tree.path, testFiles);
      final MutantVerdict verdict = switch (result.failure) {
        null => MutantVerdict.survived,
        TestFailureKind.assertion => MutantVerdict.killed,
        TestFailureKind.compile => MutantVerdict.unbuildable,
      };
      _cache[key] = verdict;
      return verdict;
    } finally {
      await tree.dispose();
    }
  }
}
