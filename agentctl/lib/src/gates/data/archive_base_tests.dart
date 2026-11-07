import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

import '../../workspace/domain/workspace.dart';
import '../domain/base_tests.dart';
import '../domain/flutter_tests.dart';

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
      final extract = Workspace(dir, ws.shell, files: ws.files);
      return {
        for (final pkg in files.keys)
          pkg: await runFlutterTests(extract, pkg, files[pkg]!),
      };
    } finally {
      await ws.shell.run('rm', ['-rf', dir], cwd: ws.root);
    }
  }

  Future<void> _extract(Workspace ws, String base, String dir) async {
    final steps = [
      ['rm', '-rf', dir],
      ['mkdir', '-p', dir],
      ['git', 'archive', '--format=tar', '-o', '$dir.tar', base],
      ['tar', '-xf', '$dir.tar', '-C', dir],
      ['rm', '-f', '$dir.tar'],
    ];
    for (final step in steps) {
      final r = await ws.shell.run(step.first, step.sublist(1), cwd: ws.root);
      if (!r.ok) throw GateError('${step.join(' ')} failed: ${r.stderr}');
    }
  }

  void _copyPubState(Workspace ws, String dir) {
    final state = [
      '.dart_tool/package_config.json',
      for (final m in ws.members())
        p.join(m, '.dart_tool/pub/workspace_ref.json'),
    ];
    for (final rel in state.where(ws.exists)) {
      final to = p.join(dir, rel);
      ws.files.createDir(p.dirname(to)).orThrow();
      ws.files.copy(ws.abs(rel), to).orThrow();
    }
  }
}
