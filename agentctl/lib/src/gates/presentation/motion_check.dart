import 'package:path/path.dart' as p;

import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/workspace.dart';

final _animation = RegExp(
  r'Animated(?!Builder\()\w+\(|AnimationController\(|TweenAnimationBuilder'
  r'|\.repeat\(|animateTo\(|showDialog|showModalBottomSheet'
  r'|CircularProgressIndicator\(|LinearProgressIndicator\('
  r'|BarChart\(|PieChart\(',
);
final _gate = RegExp(
  r'context\.motion\(|\.reduceMotion|routeAnimationStyle|disableAnimationsOf',
);
final _exempt = RegExp(r'^\s*//\s*motion-check:', multiLine: true);
final _blockComment = RegExp(r'/\*.*?\*/', dotAll: true);
final _lineComment = RegExp(r'//[^\n]*');
final _partOf = RegExp(
  '''^\\s*part\\s+of\\s+['"]([^'"]+)['"]''',
  multiLine: true,
);
const _generated = ['.g.dart', '.freezed.dart', '.config.dart'];

/// Lib files that use an animation API with no reduce-motion gate, each
/// library checked together with its `part` files (D26).
List<String> motionCheck(Workspace ws) {
  final libs = <String, List<String>>{};
  final parts = <String, String>{};
  for (final f in _libFiles(ws)) {
    final text = ws.read(f);
    final owner = _partOf.firstMatch(text)?.group(1);
    if (owner == null) {
      libs.putIfAbsent(f, () => []).add(text);
    } else {
      parts[f] = owner;
    }
  }
  for (final e in parts.entries) {
    final lib = p.posix.normalize(
      p.posix.join(p.posix.dirname(e.key), e.value),
    );
    final key = libs.containsKey(lib) ? lib : e.key;
    libs.putIfAbsent(key, () => []).add(ws.read(e.key));
  }
  return [
    for (final e in libs.entries)
      if (_flagged(e.value)) e.key,
  ]..sort();
}

bool _flagged(List<String> sources) {
  if (sources.any(_exempt.hasMatch)) return false;
  final code = [
    for (final s in sources)
      s.replaceAll(_blockComment, '').replaceAll(_lineComment, ''),
  ];
  return code.any(_animation.hasMatch) && !code.any(_gate.hasMatch);
}

Iterable<String> _libFiles(Workspace ws) sync* {
  final roots = <String>[];
  for (final top in ['packages', 'apps']) {
    if (!ws.files.exists(ws.abs(top))) continue;
    for (final e in ws.files.list(ws.abs(top)).orThrow()) {
      if (e.type != EntryType.directory) continue;
      roots.add(p.posix.join(top, p.basename(e.path), 'lib'));
    }
  }
  for (final root in roots..sort()) {
    if (!ws.files.exists(ws.abs(root))) continue;
    final files = [
      for (final e in ws.files.list(ws.abs(root), recursive: true).orThrow())
        if (e.type == EntryType.file)
          p.posix.joinAll(p.split(p.relative(e.path, from: ws.root))),
    ]..sort();
    for (final f in files) {
      if (!f.endsWith('.dart')) continue;
      if (_generated.any(f.endsWith)) continue;
      if (f.startsWith('apps/smriti/lib/dev/')) continue;
      yield f;
    }
  }
}

/// `agentctl motion-check`: the gate over [motionCheck].
GateResult motionCheckGate(Workspace ws) {
  final files = motionCheck(ws);
  return GateResult(
    'motion-check',
    ok: files.isEmpty,
    summary: files.isEmpty
        ? 'every animation is gated by reduce motion'
        : '${files.length} file(s) animate with no reduce-motion gate',
    data: {'files': files},
  );
}
