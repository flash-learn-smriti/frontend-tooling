import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/analyzer_cache.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) {
    paths.add(path);
    return const IoHostFiles().directory(path);
  }
}

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('analyzer_cache_'));

  tearDown(() => root.deleteSync(recursive: true));

  String cachePath() =>
      p.join(root.path, '.dart_tool', 'ws_runner', 'analyzer_cache');

  String markerPath() => p.join(cachePath(), '.pruned');

  void writePruneMarker(DateTime modified) {
    Directory(cachePath()).createSync(recursive: true);
    File(markerPath())
      ..writeAsStringSync('kept')
      ..setLastModifiedSync(modified);
  }

  test('is created under .dart_tool/ws_runner/analyzer_cache', () {
    analyzerByteStore(root.path);
    expect(
      Directory(p.join(root.path, '.dart_tool', 'ws_runner', 'analyzer_cache'))
          .existsSync(),
      isTrue,
    );
  });

  test('takes file access through the injected HostFiles', () {
    final _RecordingHostFiles files = _RecordingHostFiles();
    analyzerByteStore(
      root.path,
      files: files,
    ).putGet('abcdef.unlinked2', Uint8List.fromList(<int>[1]));
    expect(files.paths, contains(cachePath()));
  });

  test('prunes when the injected clock says the marker is over a day old', () {
    final DateTime real = DateTime.now();
    writePruneMarker(real.subtract(const Duration(hours: 1)));
    analyzerByteStore(root.path, now: () => real.add(const Duration(days: 2)));
    expect(File(markerPath()).readAsStringSync(), isEmpty);
  });

  test('does not prune when the injected clock says the marker is fresh', () {
    final DateTime real = DateTime.now();
    writePruneMarker(real.subtract(const Duration(days: 2)));
    analyzerByteStore(
      root.path,
      now: () => real.subtract(const Duration(days: 1, hours: 23)),
    );
    expect(File(markerPath()).readAsStringSync(), 'kept');
  });

  test('a stored value is on disk for the next process', () {
    final Uint8List bytes = Uint8List.fromList(<int>[1, 2, 3]);
    analyzerByteStore(root.path).putGet('abcdef.unlinked2', bytes);
    expect(
      File(
        p.join(
          root.path,
          '.dart_tool',
          'ws_runner',
          'analyzer_cache',
          'ab',
          'abcdef.unlinked2',
        ),
      ).readAsBytesSync(),
      bytes,
    );
  });

  test('an unknown key is a miss', () {
    expect(analyzerByteStore(root.path).get('zzzzzz.unlinked2'), isNull);
  });
}
