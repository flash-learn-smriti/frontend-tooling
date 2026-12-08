import 'dart:convert';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

class MemoryFileStore implements FileStore {
  MemoryFileStore({Map<String, String> files = const <String, String>{}}) {
    files.forEach(
      (String path, String text) => _put(_n(path), utf8.encode(text)),
    );
  }

  final Map<String, List<int>> _files = <String, List<int>>{};
  final Set<String> _dirs = <String>{};
  final Map<String, DateTime> _modified = <String, DateTime>{};
  DateTime _clock = DateTime.utc(2026);
  int _tempCounter = 0;

  static final p.Context _ctx = p.posix;

  static String _n(String path) => _ctx.normalize(path);

  static Left<Failure, T> _fail<T>(String path, String reason) =>
      Left<Failure, T>(Failure.fileSystem(path, reason));

  static const String _missing = 'No such file or directory';

  void _put(String path, List<int> bytes) {
    _files[path] = bytes;
    _modified[path] = _clock;
    _clock = _clock.add(const Duration(seconds: 1));
  }

  bool _isDir(String path) {
    if (path == '/' || _dirs.contains(path)) {
      return true;
    }
    final String prefix = '$path/';
    return _files.keys.any((String f) => f.startsWith(prefix)) ||
        _dirs.any((String d) => d.startsWith(prefix));
  }

  Iterable<String> _below(String dir) {
    final String prefix = dir == '/' ? '/' : '$dir/';
    final Set<String> out = <String>{};
    for (final String entry in <String>[..._files.keys, ..._dirs]) {
      if (!entry.startsWith(prefix) || entry == dir) {
        continue;
      }
      String cur = entry;
      while (cur != dir && cur != '/') {
        out.add(cur);
        cur = _ctx.dirname(cur);
      }
    }
    return out;
  }

  @override
  Either<Failure, String> read(String path) =>
      readBytes(path).flatMap((List<int> bytes) {
        try {
          return Right<Failure, String>(utf8.decode(bytes));
        } on FormatException catch (e) {
          return _fail(path, e.message);
        }
      });

  @override
  Either<Failure, List<int>> readBytes(String path) {
    final String f = _n(path);
    final List<int>? bytes = _files[f];
    if (bytes != null) {
      return Right<Failure, List<int>>(List<int>.of(bytes));
    }
    return _fail(path, _isDir(f) ? 'Is a directory' : _missing);
  }

  @override
  bool exists(String path) => type(path) != EntryType.notFound;

  @override
  Either<Failure, Unit> write(String path, String text) {
    final String f = _n(path);
    if (_isDir(f)) {
      return _fail(path, 'Is a directory');
    }
    _put(f, utf8.encode(text));
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> writeAtomic(String path, String text) =>
      write(path, text);

  @override
  Either<Failure, Unit> append(String path, String line) {
    final String f = _n(path);
    if (_isDir(f)) {
      return _fail(path, 'Is a directory');
    }
    _put(f, <int>[...?_files[f], ...utf8.encode('$line\n')]);
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> delete(String path, {bool recursive = false}) {
    final String f = _n(path);
    if (_files.remove(f) != null) {
      _modified.remove(f);
      return const Right<Failure, Unit>(unit);
    }
    if (!_isDir(f)) {
      return const Right<Failure, Unit>(unit);
    }
    final List<String> below = _below(f).toList();
    if (below.isNotEmpty && !recursive) {
      return _fail(path, 'Directory not empty');
    }
    for (final String e in below) {
      _files.remove(e);
      _dirs.remove(e);
      _modified.remove(e);
    }
    _dirs.remove(f);
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> createDir(String path) {
    final String f = _n(path);
    if (_files.containsKey(f)) {
      return _fail(path, 'File exists');
    }
    _dirs.add(f);
    return const Right<Failure, Unit>(unit);
  }

  @override
  EntryType type(String path, {bool followLinks = true}) {
    final String f = _n(path);
    if (_files.containsKey(f)) {
      return EntryType.file;
    }
    return _isDir(f) ? EntryType.directory : EntryType.notFound;
  }

  @override
  Either<Failure, List<FileEntry>> list(
    String dir, {
    bool recursive = false,
    bool followLinks = true,
  }) {
    final String d = _n(dir);
    if (!_isDir(d)) {
      return _fail(dir, _files.containsKey(d) ? 'Not a directory' : _missing);
    }
    final List<String> paths = _below(
      d,
    ).where((String e) => recursive || _ctx.dirname(e) == d).toList()..sort();
    return Right<Failure, List<FileEntry>>(<FileEntry>[
      for (final String e in paths) (path: e, type: type(e)),
    ]);
  }

  @override
  EntryStat stat(String path) {
    final String f = _n(path);
    final EntryType t = type(f);
    return (
      type: t,
      modified: _modified[f] ?? DateTime.utc(2026),
      size: t == EntryType.notFound ? -1 : (_files[f]?.length ?? 0),
    );
  }

  @override
  Either<Failure, Unit> setModified(String path, DateTime time) {
    final String f = _n(path);
    if (!exists(f)) {
      return _fail(path, _missing);
    }
    _modified[f] = time;
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> rename(String from, String to) {
    final String src = _n(from);
    final String dst = _n(to);
    final List<int>? bytes = _files.remove(src);
    if (bytes != null) {
      final DateTime? when = _modified.remove(src);
      _files[dst] = bytes;
      _modified[dst] = when ?? _clock;
      return const Right<Failure, Unit>(unit);
    }
    if (!_isDir(src)) {
      return _fail(from, _missing);
    }
    final String prefix = '$src/';
    for (final String e in _files.keys.toList()) {
      if (!e.startsWith(prefix)) {
        continue;
      }
      final String moved = '$dst/${e.substring(prefix.length)}';
      _files[moved] = _files.remove(e)!;
      _modified[moved] = _modified.remove(e) ?? _clock;
    }
    for (final String d in _dirs.toList()) {
      if (d == src) {
        _dirs
          ..remove(d)
          ..add(dst);
      } else if (d.startsWith(prefix)) {
        _dirs
          ..remove(d)
          ..add('$dst/${d.substring(prefix.length)}');
      }
    }
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> copy(String from, String to) {
    final List<int>? bytes = _files[_n(from)];
    if (bytes == null) {
      return _fail(from, _isDir(_n(from)) ? 'Is a directory' : _missing);
    }
    _put(_n(to), List<int>.of(bytes));
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> link(String target, String path) {
    _dirs.add(_n(path));
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, String> resolveLinks(String path) =>
      Right<Failure, String>(_n(path));

  @override
  Either<Failure, String> createTemp(String prefix) {
    final String path = '/tmp/$prefix${_tempCounter++}';
    _dirs.add(path);
    return Right<Failure, String>(path);
  }

  @override
  Either<Failure, LineSink> openAppend(String path) {
    final String f = _n(path);
    if (_isDir(f)) {
      return _fail(path, 'Is a directory');
    }
    if (!_files.containsKey(f)) {
      _put(f, const <int>[]);
    }
    return Right<Failure, LineSink>(_MemorySink(this, f));
  }
}

class _MemorySink implements LineSink {
  _MemorySink(this._store, this._path);

  final MemoryFileStore _store;
  final String _path;

  @override
  void writeln(String line) => _store.append(_path, line);

  @override
  Future<void> close() async {}
}
