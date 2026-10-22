import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/spec.dart';

String two(int n) => n.toString().padLeft(2, '0');

/// A parsed step of [chain] naming [pkg]; the optional fields add their
/// front-matter lines.
Step planStep(
  int chain,
  int n,
  String pkg, {
  String? version,
  String? tdd,
  List<String> add = const [],
  List<String> remove = const [],
}) {
  final c = two(chain);
  final id = '$c-${two(n)}';
  final path = 'docs/specs/topic/chains/$c-a/$id-a.md';
  final v = version == null ? '' : 'version: $version\n';
  final t = tdd == null ? '' : 'tdd: $tdd\n';
  final deps = add.isEmpty && remove.isEmpty
      ? ''
      : 'deps:\n'
            '  add: [${add.map((e) => '"$e"').join(', ')}]\n'
            '  remove: [${remove.join(', ')}]\n';
  return Step.parse(
    path,
    '---\nid: $id\npackages: [$pkg]\n$t$v$deps---\n# $id\n',
  );
}

Plan planOf(List<List<Step>> chains) => Plan(
  'topic',
  'docs/specs/topic',
  [
    for (var i = 0; i < chains.length; i++)
      Chain(i + 1, 'docs/specs/topic/chains/${two(i + 1)}-a', chains[i]),
  ],
  {},
  [],
  format: 3,
);

PackageBaseline baselineAt(String version) =>
    PackageBaseline(version: version, deps: {}, devDeps: {}, flutter: true);
