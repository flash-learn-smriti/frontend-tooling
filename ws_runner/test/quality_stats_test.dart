import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ws-quality-stats-test-');
  });

  tearDown(() async {
    if (root.existsSync()) {
      await root.delete(recursive: true);
    }
  });

  Future<void> write(String relative, String contents) async {
    final File file = File('${root.path}/$relative');
    await file.parent.create(recursive: true);
    await file.writeAsString(contents);
  }

  Future<String> report() async {
    final ProcessResult result = await Process.run(
      Platform.resolvedExecutable,
      <String>['bin/ws.dart', '--root', root.path, 'stats'],
      workingDirectory: Directory.current.path,
    );
    expect(result.exitCode, 0, reason: '${result.stderr}');
    return File('${root.path}/build/quality-stats/index.html').readAsString();
  }

  const String source =
      'int pick(int a) {\n'
      '  if (a == 1) return 1;\n'
      '  if (a == 2) return 2;\n'
      '  if (a == 3) return 3;\n'
      '  if (a == 4) return 4;\n'
      '  if (a == 5) return 5;\n'
      '  return 0;\n'
      '}\n';

  Future<void> writeCoverage({bool branches = true}) async {
    await write('lib/pick.dart', source);
    await write(
      'coverage/lcov.info',
      'SF:lib/pick.dart\n'
          '${<int>[1, 2, 3, 4, 5, 6, 7].map((int n) => 'DA:$n,0\n').join()}'
          '${branches ? 'BRDA:2,0,0,1\nBRDA:2,0,1,0\nBRDA:3,0,0,0\nBRDA:3,0,1,0\n' : ''}'
          'end_of_record\n',
    );
  }

  test('reports branch coverage totals and files below the limit', () async {
    await writeCoverage();

    final String html = await report();

    expect(html, contains('1 / 4 branches'));
    expect(html, contains('Branch coverage 25% is below 90%.'));
  });

  test('reports functions over the CRAP limit with their location', () async {
    await writeCoverage();

    final String html = await report();

    expect(html, contains('pick has CRAP 42.0 (limit 30).'));
    expect(html, contains('lib&#47;pick.dart:1'));
  });

  test('says how to collect branch data when coverage has none', () async {
    await writeCoverage(branches: false);

    final String html = await report();

    expect(html, contains('No branch data'));
    expect(html, contains('pick has CRAP'));
  });

  test(
    'lists critical operations with their benchmark status and time',
    () async {
      await write('lib/ops.dart', 'void fast() {}\nvoid lonely() {}\n');
      await write('tooling.yaml', 'critical_operations: tool/critical.json\n');
      await write(
        'tool/critical.json',
        jsonEncode(<String, Object?>{
          'critical': <String, Object?>{
            'lib/ops.dart': <Object?>[
              <String, Object?>{'name': 'fast', 'line': 1, 'scales': false},
              <String, Object?>{'name': 'lonely', 'line': 2, 'scales': false},
            ],
          },
          'benchmarks': <String, Object?>{
            'lib/ops.dart': <Object?>[
              <String, Object?>{
                'operation': 'fast',
                'name': 'fast, grouped',
                'baseline': <String>['fast, 10 rows'],
                'sizes': <int>[10],
                'deterministic': true,
                'isolatedSetup': true,
                'verified': true,
              },
            ],
          },
        }),
      );
      await write(
        'build/quality-stats/bench.json',
        jsonEncode(<String, Object?>{
          'rows': <Object?>[
            <String, Object?>{
              'package': 'p',
              'name': 'fast, 10 rows',
              'us': 12.5,
            },
          ],
        }),
      );

      final String html = await report();

      expect(html, contains('<td>fast</td>'));
      expect(html, contains('<td>12.50</td><td>Covered</td>'));
      expect(html, contains('<td>lonely</td>'));
      expect(html, contains('No benchmark'));
    },
  );
}
