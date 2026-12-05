import 'package:agentctl/src/plan/domain/entities/step.dart';

abstract interface class Phase {
  int get order;

  bool appliesTo(Step s);

  bool isDone(Step s);

  Future<void> run(Step s, {bool gateFirst = false});
}
