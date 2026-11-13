import 'dart:io';

import 'package:fuzz_support/fuzz_support.dart';
import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

Duration s(int n) => Duration(seconds: n);

void main() {
  group('TimingStore', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('timings'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('read returns an empty map for a missing or malformed file', () {
      expect(TimingStore('${dir.path}/none.json').read(), isEmpty);
      final bad = File('${dir.path}/bad.json')..writeAsStringSync('{oops');
      expect(TimingStore(bad.path).read(), isEmpty);
      bad.writeAsStringSync('[1, 2]');
      expect(TimingStore(bad.path).read(), isEmpty);
    });

    test('merge overwrites the finished packages and keeps the others', () {
      final path = '${dir.path}/sub/timings.json';
      final store = TimingStore(path);
      store.merge({'a': s(30), 'z': s(5)});
      store.merge({'a': s(42), 'b': s(7)});
      expect(store.read(), {'a': s(42), 'b': s(7), 'z': s(5)});
      expect(
        File(path).readAsStringSync(),
        '{\n  "a": 42.0,\n  "b": 7.0,\n  "z": 5.0\n}\n',
      );
    });
  });

  group('shards', () {
    final names = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', 'i', 'j'];

    fuzzProperty(
      'shards are disjoint, cover every package and repeat exactly',
      combine3(
        integer(min: 0, max: 10),
        integer(min: 1, max: 8),
        list(integer(min: 1, max: 500), maxLength: 10),
      ),
      (input) {
        final (count, total, secs) = input;
        final pkgs = names.take(count).toList();
        final timings = {
          for (var i = 0; i < pkgs.length && i < secs.length; i++)
            if (i.isEven) pkgs[i]: s(secs[i]),
        };
        final result = shards(pkgs, timings, total);
        expect(result, hasLength(total));
        expect(result.expand((e) => e).toList()..sort(), pkgs);
        expect(shards(pkgs, timings, total), result);
      },
    );

    test('puts a and d in shard 0 and b and c in shard 1', () {
      final t = {'a': s(100), 'b': s(60), 'c': s(50), 'd': s(40)};
      final result = shards(['d', 'c', 'b', 'a'], t, 2);
      expect(result[0].toSet(), {'a', 'd'});
      expect(result[1].toSet(), {'b', 'c'});
    });

    test(
      'an untimed package counts as the longest known time, ties by name',
      () {
        final t = {'a': s(100), 'b': s(60), 'c': s(50), 'd': s(40)};
        final result = shards(['a', 'b', 'c', 'd', 'e'], t, 2);
        expect(result[0], ['a', 'b']);
        expect(result[1], ['e', 'c', 'd']);
      },
    );

    test('one shard holds every package', () {
      expect(shards(['b', 'a'], {}, 1).single.toSet(), {'a', 'b'});
    });
  });
}
