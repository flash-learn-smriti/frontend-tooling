import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/base_tests.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

@Injectable(as: BaseTests)
class ArchiveBaseTests implements BaseTests {
  @override
  Future<Map<String, TestRun>> runAtBase(
    Workspace ws,
    String base,
    String dir,
    Map<String, List<String>> files,
  ) async {
    try {
      await _extract(ws, base, dir);
      _copyPubState(ws, dir);
      final Workspace extract = Workspace(dir, ws.shell, files: ws.files);
      return <String, TestRun>{
        for (final String pkg in files.keys)
          pkg: await runFlutterTests(extract, pkg, files[pkg]!),
      };
    } finally {
      await ws.shell.run('rm', <String>['-rf', dir], cwd: ws.root);
    }
  }

  Future<void> _extract(Workspace ws, String base, String dir) async {
    final List<List<String>> steps = <List<String>>[
      <String>['rm', '-rf', dir],
      <String>['mkdir', '-p', dir],
      <String>['git', 'archive', '--format=tar', '-o', '$dir.tar', base],
      <String>['tar', '-xf', '$dir.tar', '-C', dir],
      <String>['rm', '-f', '$dir.tar'],
    ];
    for (final List<String> step in steps) {
      final ProcResult r = await ws.shell.run(
        step.first,
        step.sublist(1),
        cwd: ws.root,
      );
      if (!r.ok) {
        throw GateError('${step.join(' ')} failed: ${r.stderr}');
      }
    }
  }

  void _copyPubState(Workspace ws, String dir) {
    final List<String> state = <String>[
      '.dart_tool/package_config.json',
      for (final String m in ws.members())
        p.join(m, '.dart_tool/pub/workspace_ref.json'),
    ];
    for (final String rel in state.where(ws.exists)) {
      final String to = p.join(dir, rel);
      ws.files.createDir(p.dirname(to)).orThrow();
      ws.files.copy(ws.abs(rel), to).orThrow();
    }
  }
}
