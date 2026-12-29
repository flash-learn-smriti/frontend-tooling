import 'dart:convert';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;

class _MemoryTree {
  final Map<String, List<int>> files = <String, List<int>>{};
  final Set<String> dirs = <String>{};
  final Map<String, DateTime> modified = <String, DateTime>{};
  DateTime clock = DateTime.utc(2026);

  String key(String path) => p.posix.normalize(path);

  void put(String path, List<int> bytes) {
    files[path] = bytes;
    modified[path] = clock;
    clock = clock.add(const Duration(seconds: 1));
  }

  bool isDir(String path) {
    if (path == '/' || dirs.contains(path)) {
      return true;
    }
    final String prefix = '$path/';
    return files.keys.any((String f) => f.startsWith(prefix)) ||
        dirs.any((String d) => d.startsWith(prefix));
  }

  Iterable<String> below(String dir) {
    final String prefix = dir == '/' ? '/' : '$dir/';
    final Set<String> out = <String>{};
    for (final String entry in <String>[...files.keys, ...dirs]) {
      if (!entry.startsWith(prefix) || entry == dir) {
        continue;
      }
      String cur = entry;
      while (cur != dir && cur != '/') {
        out.add(cur);
        cur = p.posix.dirname(cur);
      }
    }
    return out;
  }
}

class MemoryFileStore implements FileStore {
  MemoryFileStore({Map<String, String> files = const <String, String>{}}) {
    files.forEach(
      (String path, String text) =>
          _tree.put(_tree.key(path), utf8.encode(text)),
    );
  }

  final _MemoryTree _tree = _MemoryTree();
  int _tempCounter = 0;

  static Left<Failure, T> _fail<T>(String path, String reason) =>
      Left<Failure, T>(Failure.fileSystem(path, reason));

  static const String _missing = 'No such file or directory';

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
    final String f = _tree.key(path);
    final List<int>? bytes = _tree.files[f];
    if (bytes != null) {
      return Right<Failure, List<int>>(List<int>.of(bytes));
    }
    return _fail(path, _tree.isDir(f) ? 'Is a directory' : _missing);
  }

  @override
  bool exists(String path) => type(path) != EntryType.notFound;

  @override
  Either<Failure, Unit> write(String path, String text) {
    final String f = _tree.key(path);
    if (_tree.isDir(f)) {
      return _fail(path, 'Is a directory');
    }
    _tree.put(f, utf8.encode(text));
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> writeAtomic(String path, String text) =>
      write(path, text);

  @override
  Either<Failure, Unit> append(String path, String line) {
    final String f = _tree.key(path);
    if (_tree.isDir(f)) {
      return _fail(path, 'Is a directory');
    }
    _tree.put(f, <int>[...?_tree.files[f], ...utf8.encode('$line\n')]);
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> delete(String path, {bool recursive = false}) {
    final String f = _tree.key(path);
    if (_tree.files.remove(f) != null) {
      _tree.modified.remove(f);
      return const Right<Failure, Unit>(unit);
    }
    if (!_tree.isDir(f)) {
      return const Right<Failure, Unit>(unit);
    }
    final List<String> below = _tree.below(f).toList();
    if (below.isNotEmpty && !recursive) {
      return _fail(path, 'Directory not empty');
    }
    for (final String e in below) {
      _tree.files.remove(e);
      _tree.dirs.remove(e);
      _tree.modified.remove(e);
    }
    _tree.dirs.remove(f);
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> createDir(String path) {
    final String f = _tree.key(path);
    if (_tree.files.containsKey(f)) {
      return _fail(path, 'File exists');
    }
    _tree.dirs.add(f);
    return const Right<Failure, Unit>(unit);
  }

  @override
  EntryType type(String path, {bool followLinks = true}) {
    final String f = _tree.key(path);
    if (_tree.files.containsKey(f)) {
      return EntryType.file;
    }
    return _tree.isDir(f) ? EntryType.directory : EntryType.notFound;
  }

  @override
  Either<Failure, List<FileEntry>> list(
    String dir, {
    bool recursive = false,
    bool followLinks = true,
  }) {
    final String d = _tree.key(dir);
    if (!_tree.isDir(d)) {
      return _fail(
        dir,
        _tree.files.containsKey(d) ? 'Not a directory' : _missing,
      );
    }
    final List<String> paths =
        _tree
            .below(d)
            .where((String e) => recursive || p.posix.dirname(e) == d)
            .toList()
          ..sort();
    return Right<Failure, List<FileEntry>>(<FileEntry>[
      for (final String e in paths) (path: e, type: type(e)),
    ]);
  }

  @override
  EntryStat stat(String path) {
    final String f = _tree.key(path);
    final EntryType t = type(f);
    return (
      type: t,
      modified: _tree.modified[f] ?? DateTime.utc(2026),
      size: t == EntryType.notFound ? -1 : (_tree.files[f]?.length ?? 0),
    );
  }

  @override
  Either<Failure, Unit> setModified(String path, DateTime time) {
    final String f = _tree.key(path);
    if (!exists(f)) {
      return _fail(path, _missing);
    }
    _tree.modified[f] = time;
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> rename(String from, String to) {
    final String src = _tree.key(from);
    final String dst = _tree.key(to);
    final List<int>? bytes = _tree.files.remove(src);
    if (bytes != null) {
      final DateTime? when = _tree.modified.remove(src);
      _tree.files[dst] = bytes;
      _tree.modified[dst] = when ?? _tree.clock;
      return const Right<Failure, Unit>(unit);
    }
    if (!_tree.isDir(src)) {
      return _fail(from, _missing);
    }
    final String prefix = '$src/';
    for (final String e in _tree.files.keys.toList()) {
      if (!e.startsWith(prefix)) {
        continue;
      }
      final String moved = '$dst/${e.substring(prefix.length)}';
      _tree.files[moved] = _tree.files.remove(e)!;
      _tree.modified[moved] = _tree.modified.remove(e) ?? _tree.clock;
    }
    for (final String d in _tree.dirs.toList()) {
      if (d == src) {
        _tree.dirs
          ..remove(d)
          ..add(dst);
      } else if (d.startsWith(prefix)) {
        _tree.dirs
          ..remove(d)
          ..add('$dst/${d.substring(prefix.length)}');
      }
    }
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> copy(String from, String to) {
    final List<int>? bytes = _tree.files[_tree.key(from)];
    if (bytes == null) {
      return _fail(
        from,
        _tree.isDir(_tree.key(from)) ? 'Is a directory' : _missing,
      );
    }
    _tree.put(_tree.key(to), List<int>.of(bytes));
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, Unit> link(String target, String path) {
    _tree.dirs.add(_tree.key(path));
    return const Right<Failure, Unit>(unit);
  }

  @override
  Either<Failure, String> resolveLinks(String path) =>
      Right<Failure, String>(_tree.key(path));

  @override
  Either<Failure, String> createTemp(String prefix) {
    final String path = '/tmp/$prefix${_tempCounter++}';
    _tree.dirs.add(path);
    return Right<Failure, String>(path);
  }

  @override
  Either<Failure, LineSink> openAppend(String path) {
    final String f = _tree.key(path);
    if (_tree.isDir(f)) {
      return _fail(path, 'Is a directory');
    }
    if (!_tree.files.containsKey(f)) {
      _tree.put(f, const <int>[]);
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
