const String _kClose = '<!-- /generated -->';
final RegExp _openMarker = RegExp(r'^<!-- generated:([a-z]+) -->$');

String replaceGeneratedBlocks(String text, Map<String, List<String>> blocks) {
  final List<String> out = <String>[];
  final Set<String> seen = <String>{};
  String? open;
  for (final String line in text.split('\n')) {
    final String trimmed = line.trim();
    final String? opened = _openMarker.firstMatch(trimmed)?.group(1);
    if (open != null) {
      if (trimmed == _kClose) {
        out.add(line);
        open = null;
      } else if (opened != null) {
        throw FormatException(
          'generated:$opened opened inside generated:$open',
        );
      }
      continue;
    }
    if (trimmed == _kClose) {
      throw const FormatException('`<!-- /generated -->` without its marker');
    }
    out.add(line);
    if (opened == null) {
      continue;
    }
    if (!blocks.containsKey(opened)) {
      throw FormatException('unknown generated:$opened block');
    }
    if (!seen.add(opened)) {
      throw FormatException('generated:$opened block appears twice');
    }
    open = opened;
    out.addAll(blocks[opened]!);
  }
  if (open != null) {
    throw FormatException('generated:$open block is not closed');
  }
  for (final String name in blocks.keys) {
    if (!seen.contains(name)) {
      throw FormatException('missing generated:$name block');
    }
  }
  return out.join('\n');
}

List<String>? generatedBlockLines(String text, String name) {
  bool inside = false;
  final List<String> lines = <String>[];
  for (final String line in text.split('\n')) {
    final String trimmed = line.trim();
    if (!inside) {
      inside = trimmed == '<!-- generated:$name -->';
      continue;
    }
    if (trimmed == _kClose) {
      return lines;
    }
    lines.add(line);
  }
  return null;
}
