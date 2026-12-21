import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/gates/domain/diff_coverage.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'line_coverage.freezed.dart';

@freezed
abstract class LineCoverage with _$LineCoverage {
  const factory LineCoverage({required int hit, required int executable}) =
      _LineCoverage;
  const LineCoverage._();

  double get percent => executable == 0 ? 100.0 : _tenths / 10;

  int get _tenths => hit * 1000 ~/ executable;

  bool meets(double floor, {double slack = 0.5}) =>
      executable == 0 || _tenths >= ((floor - slack) * 10).round();
}

LineCoverage lineCoverageOf(String lcov, String packageDir) {
  int hit = 0;
  int executable = 0;
  for (final MapEntry<String, Map<int, int>> entry in parseLcov(lcov).entries) {
    final String path = entry.key;
    final bool inLib =
        path.startsWith('lib/') || path.contains('/$packageDir/lib/');
    if (!inLib || isGenerated(path)) {
      continue;
    }
    executable += entry.value.length;
    hit += entry.value.values.where((int count) => count > 0).length;
  }
  return LineCoverage(hit: hit, executable: executable);
}
