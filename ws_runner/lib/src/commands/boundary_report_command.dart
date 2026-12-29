import 'dart:io';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

/// How one workspace member's tests reach it: through `test/boundary/`, by
/// importing its own `src/` (inner), or neither (other).
@immutable
class BoundaryRatio {
  const BoundaryRatio({
    required this.package,
    required this.boundary,
    required this.inner,
    required this.other,
  });

  final String package;
  final int boundary;
  final int inner;
  final int other;

  @override
  bool operator ==(Object other) =>
      other is BoundaryRatio &&
      other.package == package &&
      other.boundary == boundary &&
      other.inner == inner &&
      other.other == this.other;

  @override
  int get hashCode => Object.hash(package, boundary, inner, other);

  @override
  String toString() => 'BoundaryRatio($package, $boundary, $inner, $other)';
}

final RegExp _memberTestFile = RegExp(
  r'^(apps|packages)/([^/]+)/test/.+_test\.dart$',
);

/// The ratio of each member with at least one `*_test.dart` under `test/`,
/// sorted by member name. [testSources] maps root-relative paths to sources.
List<BoundaryRatio> boundaryRatios(Map<String, String> testSources) {
  final Map<String, List<int>> counts = <String, List<int>>{};
  testSources.forEach((String path, String source) {
    final RegExpMatch? match = _memberTestFile.firstMatch(path);
    if (match == null) {
      return;
    }
    final String member = match.group(2)!;
    final List<int> tally = counts.putIfAbsent(member, () => <int>[0, 0, 0]);
    if (path.startsWith('${match.group(1)}/$member/test/boundary/')) {
      tally[0]++;
    } else if (RegExp("import\\s+['\"]package:${RegExp.escape(member)}/src/")
        .hasMatch(source)) {
      tally[1]++;
    } else {
      tally[2]++;
    }
  });
  final List<String> members = counts.keys.toList()..sort();
  return <BoundaryRatio>[
    for (final String member in members)
      BoundaryRatio(
        package: member,
        boundary: counts[member]![0],
        inner: counts[member]![1],
        other: counts[member]![2],
      ),
  ];
}

/// The report `ws boundary-report` prints.
String formatBoundaryRatios(List<BoundaryRatio> ratios) {
  String row(String name, int boundary, int inner, int other, String share) =>
      name.padRight(22) +
      '$boundary'.padLeft(9) +
      '$inner'.padLeft(9) +
      '$other'.padLeft(9) +
      share.padLeft(11);
  String share(int boundary, int total) =>
      total == 0 ? '0.0%' : '${(boundary * 100 / total).toStringAsFixed(1)}%';

  int totalBoundary = 0;
  int totalInner = 0;
  int totalOther = 0;
  final List<String> lines = <String>[
    'package'.padRight(22) +
        'boundary'.padLeft(9) +
        'inner'.padLeft(9) +
        'other'.padLeft(9) +
        'boundary%'.padLeft(11),
  ];
  for (final BoundaryRatio ratio in ratios) {
    totalBoundary += ratio.boundary;
    totalInner += ratio.inner;
    totalOther += ratio.other;
    lines.add(
      row(
        ratio.package,
        ratio.boundary,
        ratio.inner,
        ratio.other,
        share(ratio.boundary, ratio.boundary + ratio.inner + ratio.other),
      ),
    );
  }
  final int total = totalBoundary + totalInner + totalOther;
  lines.add(
    row(
      'total',
      totalBoundary,
      totalInner,
      totalOther,
      share(totalBoundary, total),
    ),
  );
  return lines.join('\n');
}

/// Prints the boundary report for the workspace at [root] to [out]. Report
/// only: always returns 0.
Future<int> runBoundaryReport({
  required String root,
  required StringSink out,
  HostFiles files = const IoHostFiles(),
}) async {
  final Map<String, String> sources = _readTestSources(root, files);
  out.writeln(formatBoundaryRatios(boundaryRatios(sources)));
  return 0;
}

Map<String, String> _readTestSources(String root, HostFiles files) {
  final Map<String, String> sources = <String, String>{};
  for (final String group in <String>['apps', 'packages']) {
    final Directory groupDir = files.directory(p.join(root, group));
    if (!groupDir.existsSync()) {
      continue;
    }
    for (final FileSystemEntity member in groupDir.listSync()) {
      _readMemberTests(root, member, sources, files);
    }
  }
  return sources;
}

void _readMemberTests(
  String root,
  FileSystemEntity member,
  Map<String, String> sources,
  HostFiles files,
) {
  final Directory testDir = files.directory(p.join(member.path, 'test'));
  if (member is! Directory || !testDir.existsSync()) {
    return;
  }
  for (final FileSystemEntity entity in testDir.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('_test.dart')) {
      final String key = p.split(p.relative(entity.path, from: root)).join('/');
      sources[key] = entity.readAsStringSync();
    }
  }
}
