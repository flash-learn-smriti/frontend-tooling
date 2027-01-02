part of 'docs_check.dart';

final RegExp _wikilink = RegExp(r'!?\[\[([^\]]+)\]\]');
final RegExp _fence = RegExp(r'^\s*(```|~~~)');
final RegExp _inlineCode = RegExp(r'`[^`\n]*`');
final RegExp _comment = RegExp('<!--.*?-->', dotAll: true);
final RegExp _heading = RegExp(r'^#{1,6}\s+(.+?)\s*#*\s*$');

void _checkLinks(
  Workspace ws,
  String f,
  String text,
  _NoteIndex index,
  List<String> issues,
) {
  final String masked = text.replaceAllMapped(
    _comment,
    (Match m) => '\n' * '\n'.allMatches(m[0]!).length,
  );
  final List<String> lines = _unfencedLines(
    const LineSplitter().convert(masked),
  );
  for (final String line in lines) {
    for (final RegExpMatch m in _wikilink.allMatches(
      line.replaceAll(_inlineCode, ''),
    )) {
      _checkLink(ws, f, m[1]!, index, issues);
    }
  }
}

void _checkLink(
  Workspace ws,
  String f,
  String raw,
  _NoteIndex index,
  List<String> issues,
) {
  // ponytail: Obsidian escapes the alias pipe in table cells as `\|`, so
  // the backslash is stripped from the link target.
  final String target = raw.split('|').first.replaceAll(r'\', '');
  final int hash = target.indexOf('#');
  final String name = hash < 0 ? target : target.substring(0, hash);
  final String? anchor = hash < 0 ? null : target.substring(hash + 1);

  final String? resolved = _resolveLinkTarget(f, raw, name, index, issues);
  if (resolved == null || anchor == null) {
    return;
  }
  if (anchor.startsWith('^') || !resolved.endsWith('.md')) {
    return;
  }
  final String heading = anchor.split('#').last;
  if (!_headings(ws.read(resolved)).contains(_norm(heading))) {
    issues.add('$f: [[$raw]] has no heading "$heading"');
  }
}

String? _resolveLinkTarget(
  String f,
  String raw,
  String name,
  _NoteIndex index,
  List<String> issues,
) {
  if (name.isEmpty) {
    return f;
  }
  if (HostProfile.current.externalNotes.contains(name)) {
    return null;
  }
  final List<String> candidates = _resolve(name, index.files, index.byName);
  if (candidates.isEmpty) {
    issues.add('$f: [[$raw]] does not resolve');
    return null;
  }
  if (candidates.length > 1) {
    issues.add(
      '$f: [[$raw]] is ambiguous (${candidates.join(', ')}); '
      'qualify it with its path',
    );
    return null;
  }
  return candidates.single;
}

List<String> _resolve(
  String name,
  List<String> files,
  Map<String, List<String>> byName,
) {
  final String bare = name.endsWith('.md')
      ? name.substring(0, name.length - 3)
      : name;
  if (!bare.contains('/')) {
    return byName[bare] ?? const <String>[];
  }
  return <String>[
    for (final String f in files)
      if (_matchesPath(f.substring(vaultRoot.length + 1), bare)) f,
  ];
}

bool _matchesPath(String rel, String target) {
  final String noExt = rel.endsWith('.md')
      ? rel.substring(0, rel.length - 3)
      : rel;
  return noExt == target || noExt.endsWith('/$target');
}

Set<String> _headings(String text) {
  final Set<String> out = <String>{};
  for (final String line in _unfencedLines(
    const LineSplitter().convert(text),
  )) {
    final RegExpMatch? m = _heading.firstMatch(line);
    if (m != null) {
      out.add(_norm(m[1]!));
    }
  }
  return out;
}

List<String> _unfencedLines(List<String> lines) {
  final List<String> out = <String>[];
  bool inFence = false;
  for (final String line in lines) {
    if (_fence.hasMatch(line)) {
      inFence = !inFence;
    } else if (!inFence) {
      out.add(line);
    }
  }
  return out;
}
