import 'dart:io';

import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  const store = IoFileStore();

  setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_fss_'));
  tearDown(() => dir.deleteSync(recursive: true));

  LineSink open(String path) =>
      store.openAppend(path).getOrElse((_) => throw StateError('left'));

  test('lines written through the sink are in the file after close, each '
      'ending in a newline (A5)', () async {
    final path = p.join(dir.path, 'out.txt');
    final sink = open(path);
    sink.writeln('one');
    sink.writeln('# stderr: boom');
    await sink.close();
    expect(File(path).readAsStringSync(), 'one\n# stderr: boom\n');
  });

  test("openAppend keeps the file's earlier content and appends after it "
      '(A5)', () async {
    final path = p.join(dir.path, 'out.txt');
    File(path).writeAsStringSync('old\n');
    final sink = open(path);
    sink.writeln('new');
    await sink.close();
    expect(File(path).readAsStringSync(), 'old\nnew\n');
  });

  test('openAppend creates the parent directory (A5)', () async {
    final path = p.join(dir.path, 'a', 'b', 'out.txt');
    final sink = open(path);
    sink.writeln('x');
    await sink.close();
    expect(File(path).readAsStringSync(), 'x\n');
  });

  test('openAppend of a path that is a directory is a Left (A5)', () {
    final path = p.join(dir.path, 'sub');
    Directory(path).createSync();
    final result = store.openAppend(path);
    expect(result.isLeft(), isTrue);
    expect(
      result.match((f) => f.message, (_) => ''),
      contains('Is a directory'),
    );
  });

  test("a second sink on the same path after close appends after the first's "
      'lines (A5)', () async {
    final path = p.join(dir.path, 'out.txt');
    final first = open(path);
    first.writeln('a');
    await first.close();
    final second = open(path);
    second.writeln('b');
    await second.close();
    expect(File(path).readAsStringSync(), 'a\nb\n');
  });
}
