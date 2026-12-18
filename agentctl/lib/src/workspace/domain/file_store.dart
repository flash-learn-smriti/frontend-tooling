import 'package:agentctl/src/core/failure.dart';
import 'package:fpdart/fpdart.dart';

enum EntryType { file, directory, link, notFound }

typedef FileEntry = ({String path, EntryType type});
typedef EntryStat = ({EntryType type, DateTime modified, int size});

abstract interface class LineSink {
  void writeln(String line);
  Future<void> close();
}

abstract interface class FileStore {
  Either<Failure, String> read(String path);
  Either<Failure, List<int>> readBytes(String path);
  bool exists(String path);
  Either<Failure, Unit> write(String path, String text);
  Either<Failure, Unit> writeAtomic(String path, String text);
  Either<Failure, Unit> append(String path, String line);
  Either<Failure, Unit> delete(String path, {bool recursive = false});
  Either<Failure, Unit> createDir(String path);
  EntryType type(String path, {bool followLinks = true});
  Either<Failure, List<FileEntry>> list(
    String dir, {
    bool recursive = false,
    bool followLinks = true,
  });
  EntryStat stat(String path);
  Either<Failure, Unit> setModified(String path, DateTime time);
  Either<Failure, Unit> rename(String from, String to);
  Either<Failure, Unit> copy(String from, String to);
  Either<Failure, Unit> link(String target, String path);
  Either<Failure, String> resolveLinks(String path);
  Either<Failure, String> createTemp(String prefix);
  Either<Failure, LineSink> openAppend(String path);
}
