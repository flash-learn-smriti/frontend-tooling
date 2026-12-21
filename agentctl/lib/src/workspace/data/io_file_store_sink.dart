part of 'io_file_store.dart';

extension on IoFileStore {
  Either<Failure, LineSink> _openAppend(String path) {
    if (FileSystemEntity.typeSync(path) == FileSystemEntityType.directory) {
      return Left<Failure, LineSink>(
        Failure.fileSystem(path, 'Is a directory'),
      );
    }
    try {
      Directory(p.dirname(path)).createSync(recursive: true);
      // ignore: close_sinks
      final IOSink sink = File(path).openWrite(mode: FileMode.append);
      return Right<Failure, LineSink>(_IoLineSink(sink));
    } on FileSystemException catch (e) {
      return Left<Failure, LineSink>(_failure(path, e));
    }
  }
}

class _IoLineSink implements LineSink {
  _IoLineSink(this._sink);

  final IOSink _sink;

  @override
  void writeln(String line) => _sink.writeln(line);

  @override
  Future<void> close() => _sink.close();
}
