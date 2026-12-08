import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/domain/mutation_gate.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:crypto/crypto.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

class FsScratchTree implements ScratchTree {
  FsScratchTree({
    required this.path,
    required this.hash,
    required this.container,
    required this.files,
  });

  @override
  final String path;
  @override
  final String hash;
  final String container;
  final FileStore files;

  @override
  Future<void> dispose() async {
    files.delete(container, recursive: true);
  }
}

Either<Failure, String> hashTree(FileStore files, String dir) {
  return files.list(dir, recursive: true, followLinks: false).flatMap((
    List<FileEntry> entries,
  ) {
    final List<String> paths =
        entries
            .where((FileEntry e) => e.type == EntryType.file)
            .map((FileEntry e) => e.path)
            .toList()
          ..sort();
    final List<int> acc = <int>[];
    for (final String path in paths) {
      final Either<Failure, List<int>> bytes = files.readBytes(path);
      if (bytes.isLeft()) {
        return left(bytes.getLeft().toNullable()!);
      }
      acc
        ..addAll(sha256.convert(p.relative(path, from: dir).codeUnits).bytes)
        ..addAll(sha256.convert(bytes.getRight().toNullable()!).bytes);
    }
    return right(sha256.convert(acc).toString());
  });
}
