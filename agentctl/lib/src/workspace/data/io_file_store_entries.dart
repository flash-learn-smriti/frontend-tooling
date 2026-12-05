part of 'io_file_store.dart';

extension on IoFileStore {
  EntryType _type(String path, {required bool followLinks}) =>
      _entryType(FileSystemEntity.typeSync(path, followLinks: followLinks));

  Either<Failure, List<FileEntry>> _list(
    String dir, {
    required bool recursive,
    required bool followLinks,
  }) {
    try {
      final List<({String path, EntryType type})> entries =
          <({String path, EntryType type})>[
            for (final FileSystemEntity e in Directory(
              dir,
            ).listSync(recursive: recursive, followLinks: followLinks))
              (
                path: e.path,
                type: switch (e) {
                  Link() => EntryType.link,
                  Directory() => EntryType.directory,
                  _ => EntryType.file,
                },
              ),
          ]..sort(
            (
              ({String path, EntryType type}) a,
              ({String path, EntryType type}) b,
            ) => a.path.compareTo(b.path),
          );
      return Right<Failure, List<FileEntry>>(entries);
    } on FileSystemException catch (e) {
      return Left<Failure, List<FileEntry>>(_failure(dir, e));
    }
  }

  EntryStat _stat(String path) {
    final FileStat s = FileStat.statSync(path);
    return (type: _entryType(s.type), modified: s.modified, size: s.size);
  }

  Either<Failure, Unit> _setModified(String path, DateTime time) {
    try {
      File(path).setLastModifiedSync(time);
      return const Right<Failure, Unit>(unit);
    } on FileSystemException catch (e) {
      return Left<Failure, Unit>(_failure(path, e));
    }
  }

  EntryType _entryType(FileSystemEntityType t) => switch (t) {
    FileSystemEntityType.file => EntryType.file,
    FileSystemEntityType.directory => EntryType.directory,
    FileSystemEntityType.link => EntryType.link,
    _ => EntryType.notFound,
  };
}
