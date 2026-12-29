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
  return files
      .list(dir, recursive: true, followLinks: false)
      .flatMap(
        (List<FileEntry> entries) =>
            _readDigests(files, dir, _filePaths(entries)),
      )
      .map(_digest);
}

List<String> _filePaths(List<FileEntry> entries) =>
    entries
        .where((FileEntry e) => e.type == EntryType.file)
        .map((FileEntry e) => e.path)
        .toList()
      ..sort();

/// Each file as its path relative to [dir] and the sha256 of its bytes, so a
/// tree's bytes are never held together in memory.
Either<Failure, List<(String, List<int>)>> _readDigests(
  FileStore files,
  String dir,
  List<String> paths,
) {
  final List<(String, List<int>)> digests = <(String, List<int>)>[];
  for (final String path in paths) {
    final Either<Failure, List<int>> bytes = files.readBytes(path);
    if (bytes.isLeft()) {
      return left(bytes.getLeft().toNullable()!);
    }
    digests.add((
      p.relative(path, from: dir),
      sha256.convert(bytes.getRight().toNullable()!).bytes,
    ));
  }
  return right(digests);
}

String _digest(List<(String, List<int>)> digests) {
  final List<int> acc = <int>[];
  for (final (String rel, List<int> digest) in digests) {
    acc
      ..addAll(sha256.convert(rel.codeUnits).bytes)
      ..addAll(digest);
  }
  return sha256.convert(acc).toString();
}
