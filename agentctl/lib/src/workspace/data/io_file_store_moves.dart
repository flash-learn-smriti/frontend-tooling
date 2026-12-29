part of 'io_file_store.dart';

extension on IoFileStore {
  Either<Failure, Unit> _rename(String from, String to) =>
      _guard<Unit>(from, () {
        if (FileSystemEntity.typeSync(from, followLinks: false) ==
            FileSystemEntityType.directory) {
          Directory(from).renameSync(to);
        } else {
          File(from).renameSync(to);
        }
        return unit;
      });

  Either<Failure, Unit> _copy(String from, String to) => _guard<Unit>(from, () {
    Directory(p.dirname(to)).createSync(recursive: true);
    File(from).copySync(to);
    return unit;
  });

  Either<Failure, Unit> _link(String target, String path) =>
      _guard<Unit>(path, () {
        Link(path).createSync(target);
        return unit;
      });

  Either<Failure, String> _resolveLinks(String path) =>
      _guard<String>(path, () => File(path).resolveSymbolicLinksSync());

  Either<Failure, String> _createTemp(String prefix) => _guard<String>(
    prefix,
    () => Directory.systemTemp.createTempSync(prefix).path,
  );
}
