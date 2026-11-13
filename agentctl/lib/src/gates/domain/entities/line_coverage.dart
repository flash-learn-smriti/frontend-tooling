import 'package:agentctl/src/core/dart_source.dart';
import 'package:agentctl/src/gates/domain/diff_coverage.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'line_coverage.freezed.dart';

/// The hand-written `lib/` lines of a package a test run hit.
@freezed
abstract class LineCoverage with _$LineCoverage {
  const LineCoverage._();
  const factory LineCoverage({required int hit, required int executable}) =
      _LineCoverage;

  /// The hit share in percent, rounded down to one decimal.
  double get percent => executable == 0 ? 100.0 : _tenths / 10;

  int get _tenths => hit * 1000 ~/ executable;

  /// Whether the share is at most [slack] points below [floor], in tenths.
  bool meets(double floor, {double slack = 0.5}) =>
      executable == 0 || _tenths >= ((floor - slack) * 10).round();
}

LineCoverage lineCoverageOf(String lcov, String packageDir) {
  var hit = 0;
  var executable = 0;
  for (final entry in parseLcov(lcov).entries) {
    final path = entry.key;
    final inLib = path.startsWith('lib/') || path.contains('/$packageDir/lib/');
    if (!inLib || isGenerated(path)) continue;
    executable += entry.value.length;
    hit += entry.value.values.where((count) => count > 0).length;
  }
  return LineCoverage(hit: hit, executable: executable);
}
