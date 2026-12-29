import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/src/io/io_host_files.dart';

void main() {
  test('opens the file and the directory at the given path', () {
    final Directory dir = Directory.systemTemp.createTempSync('host_files');
    addTearDown(() => dir.deleteSync(recursive: true));
    final String path = p.join(dir.path, 'a.txt');
    const IoHostFiles files = IoHostFiles();

    files.file(path).writeAsStringSync('hello');

    expect(File(path).readAsStringSync(), 'hello');
    expect(files.directory(dir.path).listSync().single.path, path);
  });
}
