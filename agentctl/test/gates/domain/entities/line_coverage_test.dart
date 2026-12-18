import 'package:agentctl/src/gates/domain/entities/line_coverage.dart';
import 'package:test/test.dart';

const String _kDir = 'tool/agentctl';

String _file(String sf, List<int> counts) {
  final List<String> lines = <String>[
    for (int i = 0; i < counts.length; i++) 'DA:${i + 1},${counts[i]}',
  ];
  return 'SF:$sf\n${lines.join('\n')}\nend_of_record\n';
}

void main() {
  test("counts the hit and executable lines of the package's hand-written "
      'lib/ files (A1)', () {
    final String lcov = _file('/home/u/w/tool/agentctl/lib/a.dart', <int>[
      1,
      1,
      1,
      1,
      1,
      1,
      1,
      1,
      0,
      0,
    ]);
    final LineCoverage result = lineCoverageOf(lcov, _kDir);
    expect(result.hit, 8);
    expect(result.executable, 10);
  });

  test("leaves out generated files and files outside the package's lib/ "
      '(A1)', () {
    final String lcov = <String>[
      _file('/home/u/w/tool/agentctl/lib/a.dart', <int>[1, 1, 0]),
      _file('/home/u/w/tool/agentctl/lib/src/x.g.dart', <int>[0, 0, 0, 0, 0]),
      _file('/home/u/w/tool/agentctl/test/t.dart', <int>[0, 0, 0]),
      _file('/home/u/w/packages/other/lib/c.dart', <int>[1, 1]),
    ].join();
    final LineCoverage result = lineCoverageOf(lcov, _kDir);
    expect(result.hit, 2);
    expect(result.executable, 3);
  });

  test('counts absolute and package-relative SF paths alike (A1)', () {
    final String lcov = <String>[
      _file('/home/u/w/tool/agentctl/lib/a.dart', <int>[1, 0]),
      _file('lib/b.dart', <int>[1, 1, 0]),
    ].join();
    final LineCoverage result = lineCoverageOf(lcov, _kDir);
    expect(result.hit, 3);
    expect(result.executable, 5);
  });

  test(
    'percent is rounded down to one decimal: 8901 of 10026 is 88.7 (A2)',
    () {
      expect(const LineCoverage(hit: 8901, executable: 10026).percent, 88.7);
    },
  );

  test('a package with no executable line is 100.0 (A2)', () {
    expect(const LineCoverage(hit: 0, executable: 0).percent, 100.0);
    expect(lineCoverageOf('', _kDir).percent, 100.0);
  });

  test('meets is true at the floor minus 0.5 and false a tenth below it '
      '(A5)', () {
    expect(const LineCoverage(hit: 882, executable: 1000).meets(88.7), isTrue);
    expect(const LineCoverage(hit: 881, executable: 1000).meets(88.7), isFalse);
  });
}
