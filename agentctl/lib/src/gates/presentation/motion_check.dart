import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:ws_runner/ws_runner.dart' show HostLayout;

final RegExp _animation = RegExp(
  r'Animated(?!Builder\()\w+\(|AnimationController\(|TweenAnimationBuilder'
  r'|\.repeat\(|animateTo\(|showDialog|showModalBottomSheet'
  r'|CircularProgressIndicator\(|LinearProgressIndicator\('
  r'|BarChart\(|PieChart\(',
);
final RegExp _gate = RegExp(
  r'context\.motion\(|\.reduceMotion|routeAnimationStyle|disableAnimationsOf',
);
final RegExp _exempt = RegExp(r'^\s*//\s*motion-check:', multiLine: true);
final RegExp _blockComment = RegExp(r'/\*.*?\*/', dotAll: true);
final RegExp _lineComment = RegExp(r'//[^\n]*');
final RegExp _partOf = RegExp(
  r'''^\s*part\s+of\s+['"]([^'"]+)['"]''',
  multiLine: true,
);
const List<String> _generated = <String>[
  '.g.dart',
  '.freezed.dart',
  '.config.dart',
];

List<String> motionCheck(Workspace ws) {
  final Map<String, List<String>> libs = <String, List<String>>{};
  final Map<String, String> parts = <String, String>{};
  for (final String f in _libFiles(ws)) {
    final String text = ws.read(f);
    final String? owner = _partOf.firstMatch(text)?.group(1);
    if (owner == null) {
      libs.putIfAbsent(f, () => <String>[]).add(text);
    } else {
      parts[f] = owner;
    }
  }
  for (final MapEntry<String, String> e in parts.entries) {
    final String lib = p.posix.normalize(
      p.posix.join(p.posix.dirname(e.key), e.value),
    );
    final String key = libs.containsKey(lib) ? lib : e.key;
    libs.putIfAbsent(key, () => <String>[]).add(ws.read(e.key));
  }
  return <String>[
    for (final MapEntry<String, List<String>> e in libs.entries)
      if (_flagged(e.value)) e.key,
  ]..sort();
}

bool _flagged(List<String> sources) {
  if (sources.any(_exempt.hasMatch)) {
    return false;
  }
  final List<String> code = <String>[
    for (final String s in sources)
      s.replaceAll(_blockComment, '').replaceAll(_lineComment, ''),
  ];
  return code.any(_animation.hasMatch) && !code.any(_gate.hasMatch);
}

Iterable<String> _libFiles(Workspace ws) sync* {
  for (final String root in _libRoots(ws)) {
    yield* _checkableFiles(ws, root);
  }
}

List<String> _libRoots(Workspace ws) {
  final List<String> roots = <String>[];
  for (final String top in <String>[
    for (final String r in HostLayout.codeRoots) r.substring(0, r.length - 1),
  ]) {
    if (!ws.files.exists(ws.abs(top))) {
      continue;
    }
    for (final FileEntry e in ws.files.list(ws.abs(top)).orThrow()) {
      if (e.type == EntryType.directory) {
        roots.add(p.posix.join(top, p.basename(e.path), 'lib'));
      }
    }
  }
  return roots..sort();
}

List<String> _checkableFiles(Workspace ws, String root) {
  if (!ws.files.exists(ws.abs(root))) {
    return const <String>[];
  }
  final List<String> files = <String>[
    for (final FileEntry e
        in ws.files.list(ws.abs(root), recursive: true).orThrow())
      if (e.type == EntryType.file)
        p.posix.joinAll(p.split(p.relative(e.path, from: ws.root))),
  ]..sort();
  return <String>[
    for (final String f in files)
      if (_isCheckable(f)) f,
  ];
}

bool _isCheckable(String f) {
  if (!f.endsWith('.dart') || _generated.any(f.endsWith)) {
    return false;
  }
  return !HostProfile.current.motionSkip.any(f.startsWith);
}

GateResult motionCheckGate(Workspace ws) {
  final List<String> files = motionCheck(ws);
  return GateResult(
    'motion-check',
    ok: files.isEmpty,
    summary: files.isEmpty
        ? 'every animation is gated by reduce motion'
        : '${files.length} file(s) animate with no reduce-motion gate',
    data: <String, Object?>{'files': files},
  );
}
