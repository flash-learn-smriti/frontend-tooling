import 'package:test/test.dart';
import 'package:ws_runner/src/quality/computational_isolation.dart';
import 'package:ws_runner/src/quality/context.dart';

void main() {
  group('computational-isolation', () {
    test(
      'reports substantial computation mixed with storage and UI effects',
      () {
        const String source = '''
class Controller {
  void update(List<int> values, Store store) {
    final scores = <int>[];
    for (final value in values) {
      var score = value;
      for (var i = 0; i < value; i++) {
        score = score * 31 + i;
      }
      scores.add(score);
    }
    store.save(scores);
    setState(() {});
  }
}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/controller.dart': source,
        });

        checkComputationalIsolation(context);

        expect(context.findings, hasLength(1));
        expect(context.findings.single.message, contains('update'));
      },
    );

    test('does not double count a single for-in loop as substantial', () {
      const String source = '''
void update(List<int> values, Store store) {
  for (final value in values) {
    store.save(value);
  }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/loader.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, isEmpty);
    });

    test('reports collection computation mixed with a network call', () {
      const String source = '''
Future<void> load(List<String> values, Client client) async {
  final normalized = values.map((value) => value.trim().toLowerCase()).toList();
  final sorted = normalized.where((value) => value.isNotEmpty).toList()..sort();
  await client.post(sorted);
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/loader.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('load'));
    });

    test('does not flag local Map.putIfAbsent as an external effect', () {
      const String source = '''
Map<int, int> transform(List<int> values) {
  final result = <int, int>{};
  for (final value in values) {
    for (var i = 0; i < value; i++) {
      result.putIfAbsent(value, () => value * i);
    }
  }
  return result;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/map.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, isEmpty);
    });

    test(
      'does not treat a disjoint same-name map as the receiver local map',
      () {
        const String source = '''
void update(List<int> values, Store external) {
  {
    final cache = <int, int>{};
    cache[0] = 0;
  }
  final cache = external;
  for (final value in values) {
    for (var i = 0; i < value; i++) {
      cache.putIfAbsent(value, () => value * i);
    }
  }
}
''';
        final QualityContext context = QualityContext(<String, String>{
          'lib/map.dart': source,
        });

        checkComputationalIsolation(context);

        expect(context.findings, hasLength(1));
        expect(context.findings.single.message, contains('update'));
      },
    );

    test('does not treat a shadowed external receiver as a local map', () {
      const String source = '''
void update(List<int> values, Store external) {
  final cache = <int, int>{};
  {
    final cache = external;
    for (final value in values) {
      for (var i = 0; i < value; i++) {
        cache.putIfAbsent(value, () => value * i);
      }
    }
  }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/map.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('update'));
    });

    test('does not treat a classic for-loop shadow as a local map', () {
      const String source = '''
void update(List<int> values, Store external) {
  final cache = <int, int>{};
  for (Store cache = external; values.isNotEmpty; values = <int>[]) {
    for (var i = 0; i < values.length; i++) {
      cache.putIfAbsent(i, () => i * i);
    }
  }
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/map.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('update'));
    });

    test('does not flag empty inferred local map putIfAbsent', () {
      const String source = '''
Map<dynamic, dynamic> transform(List<int> values) {
  final result = {};
  for (final value in values) {
    for (var i = 0; i < value; i++) {
      result.putIfAbsent(value, () => value * i);
    }
  }
  return result;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/map.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, isEmpty);
    });

    test('does not flag pure computation', () {
      const String source = '''
List<int> transform(List<int> values) {
  final result = <int>[];
  for (final value in values) {
    result.add(value * value + 3);
  }
  return result;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/math.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, isEmpty);
    });

    test('does not flag an isolated computational delegate', () {
      const String source = '''
void refresh(List<int> values, Store store) {
  final result = calculate(values);
  store.save(result);
}
List<int> calculate(List<int> values) {
  final result = <int>[];
  for (final value in values) {
    result.add(value * value);
  }
  return result;
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/service.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, isEmpty);
    });

    test('does not flag simple UI rendering or class names alone', () {
      const String source = '''
class NetworkStoreController {
  Widget build(BuildContext context) => Text('Loading');
  void update(Store store) => store.save('ready');
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/view.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, isEmpty);
    });

    test('reports nested computation and store effects inside an anonymous callback', () {
      const String source = '''
void update(List<int> values, Store store) {
  values.forEach((value) {
    for (var i = 0; i < value; i++) {
      for (var j = 0; j < i; j++) {
        store.save(value + i + j);
      }
    }
  });
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/callback.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('<closure>'));
    });

    test('reports nested computation and client effects inside an anonymous callback', () {
      const String source = '''
void update(List<int> values, Client client) {
  values.forEach((value) {
    for (var i = 0; i < value; i++) {
      for (var j = 0; j < i; j++) {
        client.get('/item');
      }
    }
  });
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/callback.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('<closure>'));
    });

    test('does not report StringBuffer writes inside nested loops', () {
      const String source = '''
String build(List<int> values) {
  final buffer = StringBuffer();
  for (final value in values) {
    for (var i = 0; i < value; i++) {
      buffer.write(value + i);
    }
  }
  return buffer.toString();
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/buffer.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, isEmpty);
    });

    test('scores a callback separately from pure enclosing setup', () {
      const String source = '''
void update(List<int> values, Store store) {
  final total = values.fold(0, (sum, value) => sum + value);
  values.forEach((value) {
    for (var i = 0; i < value; i++) {
      for (var j = 0; j < i; j++) {
        store.save(total + value + i + j);
      }
    }
  });
}
''';
      final QualityContext context = QualityContext(<String, String>{
        'lib/callback.dart': source,
      });

      checkComputationalIsolation(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.message, contains('<closure>'));
    });

    test('reports only target files', () {
      const String source = '''
void update(List<int> values, Store store) {
  final result = <int>[];
  for (final value in values) {
    for (var i = 0; i < value; i++) {
      result.add(value * i);
    }
  }
  store.save(result);
}
''';
      final QualityContext context = QualityContext(
        <String, String>{'lib/a.dart': source, 'lib/b.dart': source},
        targets: <String>{'lib/b.dart'},
      );

      checkComputationalIsolation(context);

      expect(context.findings, hasLength(1));
      expect(context.findings.single.path, 'lib/b.dart');
    });
  });
}
