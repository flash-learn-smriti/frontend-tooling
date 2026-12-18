import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/src/lint/analyzer_cache.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('analyzer_cache_'));

  tearDown(() => root.deleteSync(recursive: true));

  test('is created under .dart_tool/ws_runner/analyzer_cache', () {
    analyzerByteStore(root.path);
    expect(
      Directory(p.join(root.path, '.dart_tool', 'ws_runner', 'analyzer_cache'))
          .existsSync(),
      isTrue,
    );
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
