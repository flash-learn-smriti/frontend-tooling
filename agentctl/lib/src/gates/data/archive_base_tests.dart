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
      ws.files.delete(dir, recursive: true);
    }
  }

  Future<void> _extract(Workspace ws, String base, String dir) async {
    ws.files.delete(dir, recursive: true).orThrow();
    ws.files.createDir(dir).orThrow();
    final String parent = p.dirname(dir);
    final List<(List<String>, String)> steps = <(List<String>, String)>[
      (
        <String>[
          'git',
          '-c',
          'core.autocrlf=false',
          '-c',
          'core.eol=lf',
          'archive',
          '--format=tar',
          '-o',
          '$dir.tar',
          base,
        ],
        ws.root,
      ),
      (
        <String>['tar', '-xf', p.basename('$dir.tar'), '-C', p.basename(dir)],
        parent,
      ),
    ];
    for (final (List<String> step, String cwd) in steps) {
      final ProcResult r = await ws.shell.run(
        step.first,
        step.sublist(1),
        cwd: cwd,
      );
      if (!r.ok) {
        throw GateError('${step.join(' ')} failed: ${r.stderr}');
      }
    }
    ws.files.delete('$dir.tar').orThrow();
  }

  void _copyPubState(Workspace ws, String dir) {
    final List<String> state = <String>[
      '.dart_tool/package_config.json',
      for (final String m in ws.members())
        p.posix.join(m, '.dart_tool/pub/workspace_ref.json'),
    ];
    for (final String rel in state.where(ws.exists)) {
      final String to = p.join(dir, rel);
      ws.files.createDir(p.dirname(to)).orThrow();
      ws.files.copy(ws.abs(rel), to).orThrow();
    }
  }
}
