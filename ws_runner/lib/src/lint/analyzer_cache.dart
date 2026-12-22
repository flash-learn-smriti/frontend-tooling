import 'dart:io';
import 'dart:typed_data';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
// lint-allow: smriti/ignore-allowlist — the public AnalysisContextCollection takes no ByteStore, and the persistent cache is what makes fallback-coverage fast
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/analysis_context_collection.dart';
// lint-allow: smriti/ignore-allowlist — the public AnalysisContextCollection takes no ByteStore, and the persistent cache is what makes fallback-coverage fast
// ignore: implementation_imports
import 'package:analyzer/src/dart/analysis/byte_store.dart';
import 'package:path/path.dart' as p;

const int _diskBytes = 256 * 1024 * 1024;

const int _memoryBytes = 64 * 1024 * 1024;

const Duration _pruneEvery = Duration(days: 1);

const String _pruneMarker = '.pruned';

final Map<String, ByteStore> _stores = <String, ByteStore>{};

String analyzerPath(String path) => p.normalize(p.absolute(path));

AnalysisContextCollection analysisCollection(
  String packageRoot, {
  String? cacheRoot,
}) => AnalysisContextCollectionImpl(
  byteStore: cacheRoot == null ? null : analyzerByteStore(cacheRoot),
  includedPaths: <String>[analyzerPath(packageRoot)],
  sdkPath: dartSdkPath(),
);

// ponytail: the size cap is enforced once a day, oldest files first, so the
// directory may exceed it in between.
ByteStore analyzerByteStore(String root) {
  final String dir = p.join(
    p.absolute(root),
    '.dart_tool',
    'ws_runner',
    'analyzer_cache',
  );
  return _stores.putIfAbsent(dir, () {
    try {
      Directory(dir).createSync(recursive: true);
      _prune(dir);
      return MemoryCachingByteStore(_DirectoryByteStore(dir), _memoryBytes);
    } on FileSystemException {
      return MemoryByteStore();
    }
  });
}

class _DirectoryByteStore implements ByteStore {
  _DirectoryByteStore(this._dir) : _suffix = '.tmp$pid';

  final String _dir;
  final String _suffix;

  @override
  Uint8List? get(String key) {
    try {
      return File(_path(key)).readAsBytesSync();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Uint8List putGet(String key, Uint8List bytes) {
    try {
      final String path = _path(key);
      Directory(p.dirname(path)).createSync(recursive: true);
      File('$path$_suffix')
        ..writeAsBytesSync(bytes)
        ..renameSync(path);
    } on FileSystemException {
      return bytes;
    }
    return bytes;
  }

  @override
  void release(Iterable<String> keys) {}

  String _path(String key) => p.join(_dir, key.substring(0, 2), key);
}

void _prune(String dir) {
  final File marker = File(p.join(dir, _pruneMarker));
  if (marker.existsSync() &&
      DateTime.now().difference(marker.lastModifiedSync()) < _pruneEvery) {
    return;
  }
  final List<(File, FileStat)> files = <(File, FileStat)>[
    for (final FileSystemEntity e in Directory(dir).listSync(recursive: true))
      if (e is File && p.basename(e.path) != _pruneMarker) (e, e.statSync()),
  ];
  int size = files.fold(0, (int s, (File, FileStat) f) => s + f.$2.size);
  files.sort(
    ((File, FileStat) a, (File, FileStat) b) =>
        a.$2.modified.compareTo(b.$2.modified),
  );
  for (final (File file, FileStat stat) in files) {
    if (size <= _diskBytes) {
      break;
    }
    try {
      file.deleteSync();
      size -= stat.size;
    } on FileSystemException {
      continue;
    }
  }
  marker.writeAsStringSync('');
}

String? dartSdkPath() {
  final String? fromEnv = Platform.environment['DART_SDK'];
  final List<String> candidates = <String>[
    if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
    for (final String dir in (Platform.environment['PATH'] ?? '').split(
      Platform.isWindows ? ';' : ':',
    ))
      if (dir.isNotEmpty) ...<String>[
        p.join(dir, 'cache', 'dart-sdk'),
        p.join(dir, '..'),
      ],
  ];
  for (final String candidate in candidates) {
    final String normalized = p.normalize(p.absolute(candidate));
    if (File(
      p.join(
        normalized,
        'lib',
        '_internal',
        'sdk_library_metadata',
        'lib',
        'libraries.dart',
      ),
    ).existsSync()) {
      return normalized;
    }
  }
  return null;
}
