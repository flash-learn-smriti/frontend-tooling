import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart' show markdownSection;

typedef VersionRow = ({String package, String from, String to, String step});

typedef _Declared = ({
  Map<(String, String), String> versions,
  Map<String, int> order,
});

List<VersionRow>? versionRows(String planMd) {
  final String? section = markdownSection(planMd, 'Versions');
  if (section == null) {
    return null;
  }
  final List<VersionRow> rows = <VersionRow>[];
  for (final String line in section.split('\n')) {
    if (!line.trimLeft().startsWith('|')) {
      continue;
    }
    final List<String> cells = <String>[
      for (final String c in line.trim().split('|').sublist(1))
        c.replaceAll('`', '').trim(),
    ];
    if (cells.length < 5) {
      continue;
    }
    if (cells[0] == 'Package' || cells[0].startsWith('---')) {
      continue;
    }
    rows.add((package: cells[0], from: cells[1], to: cells[2], step: cells[3]));
  }
  return rows;
}

List<String> versionsTableIssues(
  Plan plan,
  String planMd,
  Map<String, PackageBaseline> baselines,
) {
  final String prefix = '${plan.dir}/plan.md: Versions: ';
  final _Declared declared = _declared(plan);
  final List<VersionRow>? rows = versionRows(planMd);
  if (rows == null) {
    return declared.versions.isEmpty
        ? <String>[]
        : <String>[
            '${prefix}no table under ## Versions, but steps set version:',
          ];
  }
  return <String>[
    ..._unlistedVersionIssues(prefix, declared.versions, rows),
    ..._orphanRowIssues(prefix, declared.versions, rows),
    ..._packageChainIssues(prefix, rows, declared.order, baselines),
  ];
}

_Declared _declared(Plan plan) {
  final Map<(String, String), String> versions = <(String, String), String>{};
  final Map<String, int> order = <String, int>{};
  for (final Chain chain in plan.chains) {
    for (final Step step in chain.steps) {
      order[step.id] = order.length;
      for (final MapEntry<String, String> e in step.versions.entries) {
        versions[(step.id, e.key)] = e.value;
      }
    }
  }
  return (versions: versions, order: order);
}

List<String> _unlistedVersionIssues(
  String prefix,
  Map<(String, String), String> stepVersions,
  List<VersionRow> rows,
) {
  final List<String> issues = <String>[];
  for (final MapEntry<(String, String), String> e in stepVersions.entries) {
    final (String id, String pkg) = e.key;
    final bool found = rows.any(
      (VersionRow r) => r.step == id && r.package == pkg && r.to == e.value,
    );
    if (!found) {
      issues.add('$prefix$id sets $pkg ${e.value} but no row says so');
    }
  }
  return issues;
}

List<String> _orphanRowIssues(
  String prefix,
  Map<(String, String), String> stepVersions,
  List<VersionRow> rows,
) {
  final List<String> issues = <String>[];
  for (final VersionRow r in rows) {
    if (stepVersions[(r.step, r.package)] != r.to) {
      issues.add(
        '${prefix}row ${r.package} ${r.from} → ${r.to} (${r.step}) matches '
        "no step's version:",
      );
    }
  }
  return issues;
}

List<String> _packageChainIssues(
  String prefix,
  List<VersionRow> rows,
  Map<String, int> order,
  Map<String, PackageBaseline> baselines,
) {
  final List<String> issues = <String>[];
  final Map<String, List<VersionRow>> byPackage = <String, List<VersionRow>>{};
  for (final VersionRow r in rows) {
    byPackage.putIfAbsent(r.package, () => <VersionRow>[]).add(r);
  }
  for (final MapEntry<String, List<VersionRow>> e in byPackage.entries) {
    final List<VersionRow> list = _inStepOrder(e.value, order);
    issues.addAll(
      _chainFromBaseline(prefix, list, _nonEmpty(baselines[e.key]?.version)),
    );
  }
  return issues;
}

List<VersionRow> _inStepOrder(List<VersionRow> rows, Map<String, int> order) =>
    <VersionRow>[...rows]..sort(
      (VersionRow a, VersionRow b) =>
          _orderOf(order, a.step).compareTo(_orderOf(order, b.step)),
    );

int _orderOf(Map<String, int> order, String step) =>
    order[step] ?? order.length;

String? _nonEmpty(String? v) => v == null || v.isEmpty ? null : v;

List<String> _chainFromBaseline(
  String prefix,
  List<VersionRow> list,
  String? baseline,
) {
  final List<String> issues = <String>[];
  String? expected = baseline;
  for (final VersionRow r in list) {
    if (expected != null && r.from != expected) {
      issues.add(
        '${prefix}row ${r.package} (${r.step}) starts from ${r.from}, '
        'expected $expected',
      );
    }
    expected = r.to;
  }
  return issues;
}
