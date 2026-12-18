import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

class WorkspaceStepTestRunner implements StepTestRunner {
  WorkspaceStepTestRunner({required this.ws});

  final Workspace ws;

  @override
  Future<StepTestResult> run(String treePath, List<String> testFiles) async {
    final TestRun r = await runFlutterTests(ws, treePath, testFiles);
    if (r.allPassed) {
      return const StepTestResult.passed();
    }
    return StepTestResult.failed(
      r.compiled ? TestFailureKind.assertion : TestFailureKind.compile,
    );
  }
}
