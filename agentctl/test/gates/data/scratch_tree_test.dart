import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/gates/data/scratch_tree.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

const String _dir = '/tree';

String _hashOf(Map<String, String> files) {
  final String? hash = hashTree(
    MemoryFileStore(
      files: <String, String>{
        for (final MapEntry<String, String> e in files.entries)
          '$_dir/${e.key}': e.value,
      },
    ),
    _dir,
  ).getRight().toNullable();
  return hash!;
}

class _UnreadableStore extends MemoryFileStore {
  _UnreadableStore(this._bad)
    : super(files: <String, String>{'$_dir/a.dart': 'a', '$_dir/b.dart': 'b'});

  final String _bad;

  @override
  Either<Failure, List<int>> readBytes(String path) => path.endsWith(_bad)
      ? left(Failure.fileSystem(path, 'read refused'))
      : super.readBytes(path);
}

void main() {
  test('the hash does not depend on listing order', () {
    // lint-allow: smriti/vacuous-asserts — the property is that two listing orders hash alike
    expect(
      _hashOf(<String, String>{
        'a.dart': 'one',
        'b.dart': 'two',
        'c/d.dart': 'three',
      }),
      _hashOf(<String, String>{
        'c/d.dart': 'three',
        'b.dart': 'two',
        'a.dart': 'one',
      }),
    );
  });

  test('the hash changes with file content', () {
    expect(
      _hashOf(<String, String>{'a.dart': 'one'}),
      isNot(_hashOf(<String, String>{'a.dart': 'uno'})),
    );
  });

  test('the hash changes with the file path', () {
    expect(
      _hashOf(<String, String>{'a.dart': 'one'}),
      isNot(_hashOf(<String, String>{'b.dart': 'one'})),
    );
  });

  test('a failing read is reported as the failure', () {
    final Either<Failure, String> r = hashTree(
      _UnreadableStore('b.dart'),
      _dir,
    );
    expect(r.isLeft(), isTrue);
    expect(r.getLeft().toNullable()!.message, contains('read refused'));
  });
}
