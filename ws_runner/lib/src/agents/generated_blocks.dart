const String _kClose = '<!-- /generated -->';
final RegExp _openMarker = RegExp(r'^<!-- generated:([a-z]+) -->$');

String replaceGeneratedBlocks(String text, Map<String, List<String>> blocks) {
  final _BlockReplacer replacer = _BlockReplacer(blocks);
  for (final String line in text.split('\n')) {
    replacer.accept(line);
  }
  replacer.finish();
  return replacer.out.join('\n');
}

class _BlockReplacer {
  _BlockReplacer(this._blocks);

  final Map<String, List<String>> _blocks;
  final List<String> out = <String>[];
  final Set<String> _seen = <String>{};
  String? _open;

  void accept(String line) {
    final String trimmed = line.trim();
    final String? opened = _openMarker.firstMatch(trimmed)?.group(1);
    if (_open != null) {
      _acceptInsideBlock(line, trimmed, opened);
    } else {
      _acceptOutsideBlock(line, trimmed, opened);
    }
  }

  void finish() {
    if (_open != null) {
      throw FormatException('generated:$_open block is not closed');
    }
    for (final String name in _blocks.keys) {
      if (!_seen.contains(name)) {
        throw FormatException('missing generated:$name block');
      }
    }
  }

  void _acceptInsideBlock(String line, String trimmed, String? opened) {
    if (trimmed == _kClose) {
      out.add(line);
      _open = null;
    } else if (opened != null) {
      throw FormatException('generated:$opened opened inside generated:$_open');
    }
  }

  void _acceptOutsideBlock(String line, String trimmed, String? opened) {
    if (trimmed == _kClose) {
      throw const FormatException('`<!-- /generated -->` without its marker');
    }
    out.add(line);
    if (opened != null) {
      _openBlock(opened);
    }
  }

  void _openBlock(String name) {
    if (!_blocks.containsKey(name)) {
      throw FormatException('unknown generated:$name block');
    }
    if (!_seen.add(name)) {
      throw FormatException('generated:$name block appears twice');
    }
    _open = name;
    out.addAll(_blocks[name]!);
  }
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
