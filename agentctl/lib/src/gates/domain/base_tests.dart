import 'package:agentctl/src/gates/domain/flutter_tests.dart';

import '../../workspace/domain/workspace.dart';

/// Test runs at a commit other than the working tree's.
abstract interface class BaseTests {
  /// Runs [files] (package-relative test files by package dir) as they
  /// were at [base], in a tree extracted to [dir] and removed afterwards.
  Future<Map<String, TestRun>> runAtBase(
    Workspace ws,
    String base,
    String dir,
    Map<String, List<String>> files,
  );
}
