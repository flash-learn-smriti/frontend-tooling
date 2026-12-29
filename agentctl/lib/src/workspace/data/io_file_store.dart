import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

part 'io_file_store_entries.dart';
part 'io_file_store_moves.dart';
part 'io_file_store_sink.dart';

@LazySingleton(as: FileStore)
class IoFileStore implements FileStore {
  const IoFileStore();

  @override
  Either<Failure, String> read(String path) {
    try {
      return Right<Failure, String>(File(path).readAsStringSync());
    } on FileSystemException catch (e) {
      return Left<Failure, String>(_failure(path, e));
    } on FormatException catch (e) {
      return Left<Failure, String>(Failure.fileSystem(path, e.message));
    }
  }

  @override
  Either<Failure, List<int>> readBytes(String path) =>
      _guard<List<int>>(path, () => File(path).readAsBytesSync());

  @override
  bool exists(String path) =>
      FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;

  @override
  Either<Failure, Unit> write(String path, String text) =>
      _guard<Unit>(path, () {
        Directory(p.dirname(path)).createSync(recursive: true);
        File(path).writeAsStringSync(text);
        return unit;
      });

  @override
  Either<Failure, Unit> writeAtomic(String path, String text) =>
      _guard<Unit>(path, () {
        Directory(p.dirname(path)).createSync(recursive: true);
        File('$path.tmp')
          ..writeAsStringSync(text, flush: true)
          ..renameSync(path);
        return unit;
      });

  @override
  Either<Failure, Unit> append(String path, String line) =>
      _guard<Unit>(path, () {
        Directory(p.dirname(path)).createSync(recursive: true);
        File(path)
            .writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
        return unit;
      });

  @override
  Either<Failure, Unit> delete(String path, {bool recursive = false}) =>
      _guard<Unit>(path, () {
        switch (FileSystemEntity.typeSync(path, followLinks: false)) {
          case FileSystemEntityType.notFound:
            break;
          case FileSystemEntityType.directory:
            Directory(path).deleteSync(recursive: recursive);
          case FileSystemEntityType.file:
          case FileSystemEntityType.link:
          case FileSystemEntityType.unixDomainSock:
          case FileSystemEntityType.pipe:
            File(path).deleteSync();
        }
        return unit;
      });

  @override
  Either<Failure, Unit> createDir(String path) => _guard<Unit>(path, () {
    Directory(path).createSync(recursive: true);
    return unit;
  });

  @override
  EntryType type(String path, {bool followLinks = true}) =>
      _type(path, followLinks: followLinks);

  @override
  Either<Failure, List<FileEntry>> list(
    String dir, {
    bool recursive = false,
    bool followLinks = true,
  }) => _list(dir, recursive: recursive, followLinks: followLinks);

  @override
  EntryStat stat(String path) => _stat(path);

  @override
  Either<Failure, Unit> setModified(String path, DateTime time) =>
      _setModified(path, time);

  @override
  Either<Failure, Unit> rename(String from, String to) => _rename(from, to);

  @override
  Either<Failure, Unit> copy(String from, String to) => _copy(from, to);

  @override
  Either<Failure, Unit> link(String target, String path) => _link(target, path);

  @override
  Either<Failure, String> resolveLinks(String path) => _resolveLinks(path);

  @override
  Either<Failure, String> createTemp(String prefix) => _createTemp(prefix);

  @override
  Either<Failure, LineSink> openAppend(String path) => _openAppend(path);

  Either<Failure, T> _guard<T>(String path, T Function() io) {
    try {
      return Right<Failure, T>(io());
    } on FileSystemException catch (e) {
      return Left<Failure, T>(_failure(path, e));
    }
  }

  Failure _failure(String path, FileSystemException e) =>
      Failure.fileSystem(path, e.osError?.message ?? e.message);
}
