import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  const store = IoFileStore();
  const ok = Right<Failure, Unit>(unit);

  setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_fsw_'));
  tearDown(() => dir.deleteSync(recursive: true));

  List<String> names(String d) =>
      [for (final e in Directory(d).listSync()) p.basename(e.path)]..sort();

  test('writeAtomic replaces the content and leaves no .tmp file (A2)', () {
    final path = p.join(dir.path, 'n', 'state.json');
    expect(store.writeAtomic(path, 'one'), ok);
    expect(store.writeAtomic(path, 'two'), ok);
    expect(File(path).readAsStringSync(), 'two');
    expect(names(p.dirname(path)), ['state.json']);
  });

  test('after writeAtomic a stray .tmp planted beside the path never '
      'changes what read returns (A2)', () {
    final path = p.join(dir.path, 'state.json');
    expect(store.writeAtomic(path, 'good'), ok);
    File('$path.tmp').writeAsStringSync('half');
    expect(store.read(path), const Right<Failure, String>('good'));
  });

  test('append twice on a missing file yields line, newline, line, newline, '
      'parents created (A3)', () {
    final path = p.join(dir.path, 'a', 'b', 'log.txt');
    expect(store.append(path, 'line'), ok);
    expect(store.append(path, 'line'), ok);
    expect(File(path).readAsStringSync(), 'line\nline\n');
  });

  test('delete removes a file and is Right(unit) for a missing path (A3)', () {
    final path = p.join(dir.path, 'f.txt');
    File(path).writeAsStringSync('x');
    expect(store.delete(path), ok);
    expect(File(path).existsSync(), isFalse);
    expect(store.delete(path), ok);
  });

  test('delete with recursive removes a tree and without it is a Left for a '
      'non-empty directory (A3)', () {
    final tree = p.join(dir.path, 'tree');
    File(p.join(tree, 'sub', 'f.txt'))
      ..createSync(recursive: true)
      ..writeAsStringSync('x');
    expect(store.delete(tree).isLeft(), isTrue);
    expect(Directory(tree).existsSync(), isTrue);
    expect(store.delete(tree, recursive: true), ok);
    expect(Directory(tree).existsSync(), isFalse);
  });

  test('createDir creates every missing parent and is Right(unit) when it '
      'exists (A3)', () {
    final path = p.join(dir.path, 'a', 'b', 'c');
    expect(store.createDir(path), ok);
    expect(Directory(path).existsSync(), isTrue);
    expect(store.createDir(path), ok);
  });
}
