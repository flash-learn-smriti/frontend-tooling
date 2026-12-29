import 'dart:io';

import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late String file;
  late String sub;
  late String link;
  const IoFileStore store = IoFileStore();
  final String missingFile = Platform.isWindows
      ? 'The system cannot find the file specified'
      : 'No such file or directory';
  final String missingDir = Platform.isWindows
      ? 'The system cannot find the path specified'
      : 'No such file or directory';

  setUp(() {
    dir = Directory.systemTemp.createTempSync('agentctl_fse_');
    file = p.join(dir.path, 'a.txt');
    sub = p.join(dir.path, 'sub');
    link = p.join(dir.path, 'ln');
    File(file).writeAsStringSync('hello');
    Directory(sub).createSync();
    File(p.join(sub, 'inner.txt')).writeAsStringSync('x');
    Link(link).createSync(file);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  List<String> paths(Either<Failure, List<FileEntry>> r) => <String>[
    for (final FileEntry e in r.getOrElse((_) => const <FileEntry>[])) e.path,
  ];

  test('type answers file, directory and notFound (A4)', () {
    expect(store.type(file), EntryType.file);
    expect(store.type(sub), EntryType.directory);
    expect(store.type(p.join(dir.path, 'missing')), EntryType.notFound);
  });

  test('type of a symlink is link only with followLinks false, '
      "else the target's type (A4)", () {
    expect(store.type(link, followLinks: false), EntryType.link);
    expect(store.type(link), EntryType.file);
    expect(store.type(file, followLinks: false), EntryType.file);
  });

  test("list returns the directory's entries with their types sorted by "
      'path (A4)', () {
    final Either<Failure, List<FileEntry>> result = store.list(
      dir.path,
      followLinks: false,
    );
    expect(result.isRight(), isTrue);
    expect(
      result.getOrElse((_) => const <FileEntry>[]),
      <({String path, EntryType type})>[
        (path: file, type: EntryType.file),
        (path: link, type: EntryType.link),
        (path: sub, type: EntryType.directory),
      ],
    );
  });

  test('list with recursive descends and list of a missing directory is a '
      'Left (A4)', () {
    final String inner = p.join(sub, 'inner.txt');
    expect(paths(store.list(dir.path)), isNot(contains(inner)));
    final List<String> deep = paths(store.list(dir.path, recursive: true));
    expect(deep, contains(inner));
    expect(deep, <String>[...deep]..sort());
    final String missing = p.join(dir.path, 'nope');
    expect(
      store.list(missing),
      Left<Failure, List<FileEntry>>(Failure.fileSystem(missing, missingDir)),
    );
  });

  test('stat gives type, modified and size, and notFound for a missing '
      'path (A4)', () {
    final EntryStat s = store.stat(file);
    expect(s.type, EntryType.file);
    expect(s.size, 5);
    expect(s.modified, File(file).statSync().modified);
    expect(store.stat(sub).type, EntryType.directory);
    final EntryStat gone = store.stat(p.join(dir.path, 'missing'));
    expect(gone.type, EntryType.notFound);
    expect(gone.size, -1);
  });

  test('setModified changes the mtime stat reports (A4)', () {
    final DateTime time = DateTime.utc(2020, 1, 2, 3, 4, 5);
    expect(store.stat(file).modified, isNot(time));
    expect(store.setModified(file, time), const Right<Failure, Unit>(unit));
    expect(store.stat(file).modified.toUtc(), time);
    final String missing = p.join(dir.path, 'missing');
    expect(
      store.setModified(missing, time),
      Left<Failure, Unit>(Failure.fileSystem(missing, missingFile)),
    );
  });
}
