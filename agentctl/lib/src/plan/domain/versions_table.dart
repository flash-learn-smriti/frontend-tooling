import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart' show markdownSection;

/// A row of plan.md's `## Versions` table.
typedef VersionRow = ({String package, String from, String to, String step});

/// The rows under `## Versions` in [planMd]; null without that heading.
List<VersionRow>? versionRows(String planMd) {
  final section = markdownSection(planMd, 'Versions');
  if (section == null) return null;
  final rows = <VersionRow>[];
  for (final line in section.split('\n')) {
    if (!line.trimLeft().startsWith('|')) continue;
    final cells = [
      for (final c in line.trim().split('|').sublist(1))
        c.replaceAll('`', '').trim(),
    ];
    if (cells.length < 5) continue;
    if (cells[0] == 'Package' || cells[0].startsWith('---')) continue;
    rows.add((package: cells[0], from: cells[1], to: cells[2], step: cells[3]));
  }
  return rows;
}

/// Where the Versions table and the steps' `version:` disagree.
List<String> versionsTableIssues(
  Plan plan,
  String planMd,
  Map<String, PackageBaseline> baselines,
) {
  final prefix = '${plan.dir}/plan.md: Versions: ';
  final stepVersions = <(String, String), String>{};
  final order = <String, int>{};
  for (final chain in plan.chains) {
    for (final step in chain.steps) {
      order[step.id] = order.length;
      for (final e in step.versions.entries) {
        stepVersions[(step.id, e.key)] = e.value;
      }
    }
  }
  final rows = versionRows(planMd);
  if (rows == null) {
    return stepVersions.isEmpty
        ? []
        : ['${prefix}no table under ## Versions, but steps set version:'];
  }
  final issues = <String>[];
  for (final e in stepVersions.entries) {
    final (id, pkg) = e.key;
    final found = rows.any(
      (r) => r.step == id && r.package == pkg && r.to == e.value,
    );
    if (!found) {
      issues.add('$prefix$id sets $pkg ${e.value} but no row says so');
    }
  }
  for (final r in rows) {
    if (stepVersions[(r.step, r.package)] != r.to) {
      issues.add(
        '${prefix}row ${r.package} ${r.from} → ${r.to} (${r.step}) matches '
        "no step's version:",
      );
    }
  }
  final byPackage = <String, List<VersionRow>>{};
  for (final r in rows) {
    byPackage.putIfAbsent(r.package, () => []).add(r);
  }
  for (final e in byPackage.entries) {
    final list = [...e.value]
      ..sort(
        (a, b) => (order[a.step] ?? order.length).compareTo(
          order[b.step] ?? order.length,
        ),
      );
    String? expected = baselines[e.key]?.version;
    if (expected != null && expected.isEmpty) expected = null;
    for (final r in list) {
      if (expected != null && r.from != expected) {
        issues.add(
          '${prefix}row ${r.package} (${r.step}) starts from ${r.from}, '
          'expected $expected',
        );
      }
      expected = r.to;
    }
  }
  return issues;
}
