import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

String two(int n) => n.toString().padLeft(2, '0');

final _sources = Expando<String>('step source');

/// The source [planStep] parsed [step] from.
String stepSource(Step step) => _sources[step]!;

/// Writes [step]'s source to its path in [ws].
void writeStep(Workspace ws, Step step) =>
    ws.write(step.path, stepSource(step));

/// A note at `docs/specs/topic/notes/<name>.md`.
LinkedNote noteOf({
  required String name,
  String? kind,
  String? id,
  String? topic = 'topic',
  String body = '',
  bool specNote = true,
}) => LinkedNote(
  path: 'docs/specs/topic/notes/$name.md',
  name: name,
  body: body,
  topic: topic,
  kind: kind,
  id: id,
  specNote: specNote,
);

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
  List<String> upgrade = const [],
  List<String> decisions = const [],
  List<String> cases = const [],
}) {
  final c = two(chain);
  final id = '$c-${two(n)}';
  final path = 'docs/specs/topic/chains/$c-a/$id-a.md';
  final v = version == null ? '' : 'version: $version\n';
  final t = tdd == null ? '' : 'tdd: $tdd\n';
  final deps = add.isEmpty && remove.isEmpty && upgrade.isEmpty
      ? ''
      : 'deps:\n'
            '  add: [${add.map((e) => '"$e"').join(', ')}]\n'
            '  remove: [${remove.join(', ')}]\n'
            '  upgrade: [${upgrade.map((e) => '"$e"').join(', ')}]\n';
  final d = decisions.isEmpty ? '' : 'decisions: [${decisions.join(', ')}]\n';
  final tests = cases.isEmpty
      ? ''
      : 'tests:\n  - file: test/${id}_test.dart\n    cases:\n'
            '${cases.map((e) => '      - "$e"\n').join()}';
  final source =
      '---\nid: $id\npackages: [$pkg]\n$t$v$d$tests$deps---\n# $id\n';
  final step = Step.parse(path, source);
  _sources[step] = source;
  return step;
}

Plan planOf(List<List<Step>> chains, {int format = 3}) => Plan(
  'topic',
  'docs/specs/topic',
  [
    for (var i = 0; i < chains.length; i++)
      Chain(i + 1, 'docs/specs/topic/chains/${two(i + 1)}-a', chains[i]),
  ],
  {},
  [],
  format: format,
);

PackageBaseline baselineAt(String version) =>
    PackageBaseline(version: version, deps: {}, devDeps: {}, flutter: true);
