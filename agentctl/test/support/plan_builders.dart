import 'package:agentctl/src/plan/domain/entities/linked_note.dart';
import 'package:agentctl/src/plan/domain/entities/package_baseline.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';

String two(int n) => n.toString().padLeft(2, '0');

final Expando<String> _kSources = Expando<String>('step source');

String stepSource(Step step) => _kSources[step]!;

void writeStep(Workspace ws, Step step) =>
    ws.write(step.path, stepSource(step));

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

Step planStep(
  int chain,
  int n,
  String pkg, {
  String? version,
  String? tdd,
  List<String> add = const <String>[],
  List<String> remove = const <String>[],
  List<String> upgrade = const <String>[],
  List<String> decisions = const <String>[],
  List<String> cases = const <String>[],
}) {
  final String c = two(chain);
  final String id = '$c-${two(n)}';
  final String path = 'docs/specs/topic/chains/$c-a/$id-a.md';
  final String v = version == null ? '' : 'version: $version\n';
  final String t = tdd == null ? '' : 'tdd: $tdd\n';
  final String deps = add.isEmpty && remove.isEmpty && upgrade.isEmpty
      ? ''
      : 'deps:\n'
            '  add: [${add.map((String e) => '"$e"').join(', ')}]\n'
            '  remove: [${remove.join(', ')}]\n'
            '  upgrade: [${upgrade.map((String e) => '"$e"').join(', ')}]\n';
  final String d = decisions.isEmpty
      ? ''
      : 'decisions: [${decisions.join(', ')}]\n';
  final String tests = cases.isEmpty
      ? ''
      : 'tests:\n  - file: test/${id}_test.dart\n    cases:\n'
            '${cases.map((String e) => '      - "$e"\n').join()}';
  final String source =
      '---\nid: $id\npackages: [$pkg]\n$t$v$d$tests$deps---\n# $id\n';
  final Step step = Step.parse(path, source);
  _kSources[step] = source;
  return step;
}

Plan planOf(List<List<Step>> chains, {int format = 3}) => Plan(
  'topic',
  'docs/specs/topic',
  <Chain>[
    for (int i = 0; i < chains.length; i++)
      Chain(i + 1, 'docs/specs/topic/chains/${two(i + 1)}-a', chains[i]),
  ],
  <String>{},
  <String>[],
  format: format,
);

PackageBaseline baselineAt(String version) => PackageBaseline(
  version: version,
  deps: <String>{},
  devDeps: <String>{},
  flutter: true,
);
