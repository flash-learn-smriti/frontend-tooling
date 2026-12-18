import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/tree_copier.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

@LazySingleton(as: TreeCopier)
class CpTreeCopier implements TreeCopier {
  CpTreeCopier(this.shell, this.files);

  static const int _maxPaths = 500;
  static const int _maxChars = 64 * 1024;

  final Shell shell;
  final FileStore files;
  Future<bool>? _gnu;

  @override
  Future<bool> available() => _gnu ??= _probe();

  Future<bool> _probe() async {
    final ProcResult r = await shell.run('cp', const <String>['--version']);
    return r.ok && r.stdout.contains('GNU');
  }

  @override
  Future<Either<Failure, Unit>> copy(
    String root,
    List<String> relPaths,
    String to,
  ) async {
    final Either<Failure, Unit> made = files.createDir(to);
    if (made.isLeft()) {
      return made;
    }
    for (final List<String> chunk in _chunks(relPaths)) {
      final ProcResult r = await shell.run('cp', <String>[
        '-a',
        '--reflink=auto',
        '--parents',
        '-t',
        to,
        '--',
        ...chunk,
      ], cwd: root);
      if (!r.ok) {
        return left(Failure.process('cp', r.exitCode, r.stderr));
      }
    }
    return right(unit);
  }

  static List<List<String>> _chunks(List<String> paths) {
    final List<List<String>> out = <List<String>>[];
    List<String> current = <String>[];
    int chars = 0;
    for (final String path in paths) {
      if (current.isNotEmpty &&
          (current.length == _maxPaths || chars + path.length > _maxChars)) {
        out.add(current);
        current = <String>[];
        chars = 0;
      }
      current.add(path);
      chars += path.length;
    }
    if (current.isNotEmpty) {
      out.add(current);
    }
    return out;
  }
}
