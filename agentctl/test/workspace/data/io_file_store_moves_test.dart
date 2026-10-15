import 'dart:io';

import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  const store = IoFileStore();

  setUp(() => dir = Directory.systemTemp.createTempSync('agentctl_fsm_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('rename moves a file and replaces an existing target (A4)', () {
    final from = p.join(dir.path, 'from.txt');
    final to = p.join(dir.path, 'to.txt');
    File(from).writeAsStringSync('new');
    File(to).writeAsStringSync('old');
    expect(store.rename(from, to).isRight(), isTrue);
    expect(File(from).existsSync(), isFalse);
    expect(File(to).readAsStringSync(), 'new');
  });

  test('rename of a missing source is a Left (A4)', () {
    final to = p.join(dir.path, 'to.txt');
    expect(store.rename(p.join(dir.path, 'nope'), to).isLeft(), isTrue);
    expect(File(to).existsSync(), isFalse);
  });

  test("copy copies the bytes and creates the target's parents (A4)", () {
    final from = p.join(dir.path, 'from.bin');
    final to = p.join(dir.path, 'a', 'b', 'to.bin');
    File(from).writeAsBytesSync([0, 1, 2, 255]);
    expect(store.copy(from, to).isRight(), isTrue);
    expect(File(to).readAsBytesSync(), [0, 1, 2, 255]);
    expect(File(from).readAsBytesSync(), [0, 1, 2, 255]);
  });

  test('copy of a missing source is a Left (A4)', () {
    final to = p.join(dir.path, 'out', 'to.txt');
    expect(store.copy(p.join(dir.path, 'nope'), to).isLeft(), isTrue);
    expect(File(to).existsSync(), isFalse);
  });

  test('resolveLinks follows a symlink to its target and is a Left for a '
      'missing path (A4)', () {
    final target = p.join(dir.path, 'target.txt');
    final link = p.join(dir.path, 'ln');
    File(target).writeAsStringSync('x');
    Link(link).createSync(target);
    final expected = File(target).resolveSymbolicLinksSync();
    expect(store.resolveLinks(link).getOrElse((_) => ''), expected);
    expect(store.resolveLinks(p.join(dir.path, 'nope')).isLeft(), isTrue);
  });

  test('createTemp makes an empty directory under the system temp dir whose '
      'name starts with the prefix (A4)', () {
    final made = store.createTemp('agentctl_fsm_tmp_').getOrElse((_) => '');
    addTearDown(() {
      if (made.isNotEmpty && Directory(made).existsSync()) {
        Directory(made).deleteSync(recursive: true);
      }
    });
    expect(made, isNotEmpty);
    expect(Directory(made).existsSync(), isTrue);
    expect(Directory(made).listSync(), isEmpty);
    expect(p.basename(made), startsWith('agentctl_fsm_tmp_'));
    expect(p.equals(p.dirname(made), Directory.systemTemp.path), isTrue);
  });
}
