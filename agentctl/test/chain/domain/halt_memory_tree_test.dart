import 'dart:io';

import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';

void main() {
  late Fixture f;

  setUp(() async => f = await Fixture.create());
  tearDown(() => f.dispose());

  Future<HaltState> read() => HaltState.read(
    f.ws,
    repoFor(f.ws),
    Chain(1, 'chains/01-x', <Step>[]),
    'k',
  );

  test(
    'an untracked directory or symlink to one hashes by path only',
    () async {
      Directory('${f.dir.path}/nested').createSync();
      Directory('${f.dir.path}/target').createSync();
      Link('${f.dir.path}/link').createSync('target');
      f.write('target/file.txt', 'x');

      final HaltState first = await read();

      expect((await read()).tree, first.tree);
    },
  );
}
