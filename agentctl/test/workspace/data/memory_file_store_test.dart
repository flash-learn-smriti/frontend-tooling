import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

T right<T>(Either<Failure, T> e) =>
    e.getOrElse((f) => fail('expected Right, got Left(${f.message})'));

void main() {
  test('write then read round-trips and read of a missing path is '
      'Left(Failure.fileSystem) (A14)', () {
    final store = MemoryFileStore();
    expect(
      store.write('/w/a/b.txt', 'hello'),
      const Right<Failure, Unit>(unit),
    );
    expect(right(store.read('/w/a/b.txt')), 'hello');
    expect(
      store.read('/w/missing.txt'),
      const Left<Failure, String>(
        Failure.fileSystem('/w/missing.txt', 'No such file or directory'),
      ),
    );
  });

  test('writeAtomic, append and delete behave as on disk, delete of a missing '
      'path being Right (A14)', () {
    final store = MemoryFileStore(files: {'/w/f.txt': 'old'});
    expect(store.writeAtomic('/w/f.txt', 'new').isRight(), isTrue);
    expect(right(store.read('/w/f.txt')), 'new');
    expect(store.append('/w/log/x.log', 'one').isRight(), isTrue);
    expect(store.append('/w/log/x.log', 'two').isRight(), isTrue);
    expect(right(store.read('/w/log/x.log')), 'one\ntwo\n');
    expect(store.delete('/w/f.txt'), const Right<Failure, Unit>(unit));
    expect(store.exists('/w/f.txt'), isFalse);
    expect(store.delete('/w/nothing'), const Right<Failure, Unit>(unit));
    expect(
      store.delete('/w/log'),
      const Left<Failure, Unit>(
        Failure.fileSystem('/w/log', 'Directory not empty'),
      ),
    );
    expect(store.delete('/w/log', recursive: true).isRight(), isTrue);
    expect(store.exists('/w/log/x.log'), isFalse);
    expect(store.exists('/w/log'), isFalse);
  });

  test('type and exists answer file, directory and notFound, parents of a '
      'seeded path existing (A14)', () {
    final store = MemoryFileStore(files: {'/w/a/b/c.txt': 'x'});
    expect(store.type('/w/a/b/c.txt'), EntryType.file);
    expect(store.type('/w/a/b'), EntryType.directory);
    expect(store.type('/w/a'), EntryType.directory);
    expect(store.type('/w/zzz'), EntryType.notFound);
    expect(store.exists('/w/a/b'), isTrue);
    expect(store.exists('/w/a/b/c.txt'), isTrue);
    expect(store.exists('/w/zzz'), isFalse);
    expect(store.createDir('/w/new/deep').isRight(), isTrue);
    expect(store.type('/w/new/deep'), EntryType.directory);
    expect(store.type('/w/new'), EntryType.directory);
    expect(
      store.read('/w/a'),
      const Left<Failure, String>(Failure.fileSystem('/w/a', 'Is a directory')),
    );
  });

  test('list is sorted, carries types and descends with recursive; a missing '
      'directory is a Left (A14)', () {
    final store = MemoryFileStore(
      files: {'/w/d/b.txt': '1', '/w/d/a.txt': '2', '/w/d/sub/c.txt': '3'},
    );
    expect(right(store.list('/w/d')), [
      (path: '/w/d/a.txt', type: EntryType.file),
      (path: '/w/d/b.txt', type: EntryType.file),
      (path: '/w/d/sub', type: EntryType.directory),
    ]);
    expect(right(store.list('/w/d', recursive: true)), [
      (path: '/w/d/a.txt', type: EntryType.file),
      (path: '/w/d/b.txt', type: EntryType.file),
      (path: '/w/d/sub', type: EntryType.directory),
      (path: '/w/d/sub/c.txt', type: EntryType.file),
    ]);
    expect(
      store.list('/w/none'),
      const Left<Failure, List<FileEntry>>(
        Failure.fileSystem('/w/none', 'No such file or directory'),
      ),
    );
  });

  test('rename, copy, resolveLinks and createTemp behave as on disk (A14)', () {
    final store = MemoryFileStore(files: {'/w/a.txt': 'data'});
    expect(store.rename('/w/a.txt', '/w/x/b.txt').isRight(), isTrue);
    expect(store.exists('/w/a.txt'), isFalse);
    expect(right(store.read('/w/x/b.txt')), 'data');
    expect(
      store.rename('/w/a.txt', '/w/c.txt'),
      const Left<Failure, Unit>(
        Failure.fileSystem('/w/a.txt', 'No such file or directory'),
      ),
    );
    expect(store.copy('/w/x/b.txt', '/w/y/z/c.txt').isRight(), isTrue);
    expect(right(store.read('/w/y/z/c.txt')), 'data');
    expect(right(store.read('/w/x/b.txt')), 'data');
    expect(store.copy('/w/none', '/w/d.txt').isLeft(), isTrue);
    expect(right(store.resolveLinks('/w/x/../x/b.txt')), '/w/x/b.txt');
    final t1 = right(store.createTemp('pre_'));
    final t2 = right(store.createTemp('pre_'));
    expect(t1, startsWith('/tmp/pre_'));
    expect(t2, startsWith('/tmp/pre_'));
    expect(t1, isNot(t2));
    expect(store.type(t1), EntryType.directory);
  });

  test('openAppend appends lines readable after close and stat reports the '
      'size (A14)', () async {
    final store = MemoryFileStore();
    final sink = right(store.openAppend('/w/s/out.log'));
    sink.writeln('abc');
    sink.writeln('de');
    await sink.close();
    expect(right(store.read('/w/s/out.log')), 'abc\nde\n');
    final stat = store.stat('/w/s/out.log');
    expect(stat.type, EntryType.file);
    expect(stat.size, 7);
    expect(store.stat('/w/none').type, EntryType.notFound);
    expect(store.stat('/w/none').size, -1);
    final before = stat.modified;
    store.write('/w/s/out.log', 'zz');
    expect(store.stat('/w/s/out.log').modified.isAfter(before), isTrue);
    final when = DateTime.utc(2030, 5, 6);
    expect(store.setModified('/w/s/out.log', when).isRight(), isTrue);
    expect(store.stat('/w/s/out.log').modified, when);
  });

  test('stat of a missing path reports size -1 like FileStat', () {
    final stat = MemoryFileStore().stat('/w/none');
    expect(stat.type, EntryType.notFound);
    expect(stat.size, -1);
  });
}
