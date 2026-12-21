import 'package:agentctl/src/gates/domain/flutter_tests.dart';

import 'package:agentctl/src/workspace/domain/workspace.dart';

abstract interface class BaseTests {
  Future<Map<String, TestRun>> runAtBase(
    Workspace ws,
    String base,
    String dir,
    Map<String, List<String>> files,
  );
}
