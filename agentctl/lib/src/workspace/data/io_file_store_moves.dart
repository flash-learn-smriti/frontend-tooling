part of 'io_file_store.dart';

extension on IoFileStore {
  Either<Failure, Unit> _rename(String from, String to) {
    try {
      if (FileSystemEntity.typeSync(from, followLinks: false) ==
          FileSystemEntityType.directory) {
        Directory(from).renameSync(to);
      } else {
        File(from).renameSync(to);
      }
      return const Right<Failure, Unit>(unit);
    } on FileSystemException catch (e) {
      return Left<Failure, Unit>(_failure(from, e));
    }
  }

  Either<Failure, Unit> _copy(String from, String to) {
    try {
      Directory(p.dirname(to)).createSync(recursive: true);
      File(from).copySync(to);
      return const Right<Failure, Unit>(unit);
    } on FileSystemException catch (e) {
      return Left<Failure, Unit>(_failure(from, e));
    }
  }

  Either<Failure, Unit> _link(String target, String path) {
    try {
      Link(path).createSync(target);
      return const Right<Failure, Unit>(unit);
    } on FileSystemException catch (e) {
      return Left<Failure, Unit>(_failure(path, e));
    }
  }

  Either<Failure, String> _resolveLinks(String path) {
    try {
      return Right<Failure, String>(File(path).resolveSymbolicLinksSync());
    } on FileSystemException catch (e) {
      return Left<Failure, String>(_failure(path, e));
    }
  }

  Either<Failure, String> _createTemp(String prefix) {
    try {
      return Right<Failure, String>(
        Directory.systemTemp.createTempSync(prefix).path,
      );
    } on FileSystemException catch (e) {
      return Left<Failure, String>(_failure(prefix, e));
    }
  }
}
