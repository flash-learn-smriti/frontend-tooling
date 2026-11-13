import 'package:agentctl/src/plan/domain/entities/step.dart';

/// One phase of a step, run by the step pipeline in [order].
abstract interface class Phase {
  /// Position in the pipeline: red 10, green 20, snap 30, polish 40, check 50.
  int get order;

  /// Whether this phase runs for [s] at all.
  bool appliesTo(Step s);

  /// Whether this phase already finished for [s] in an earlier run.
  bool isDone(Step s);

  /// Runs the phase; [gateFirst] re-runs the gate before the agent after a
  /// human fix.
  Future<void> run(Step s, {bool gateFirst = false});
}
