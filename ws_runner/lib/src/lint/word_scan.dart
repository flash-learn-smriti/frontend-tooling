bool _isTrimSpace(int c) {
  if (c < 0x80) {
    return c == 0x20 || (c >= 0x09 && c <= 0x0D);
  }
  return _isWideTrimSpace(c);
}

bool _isWideTrimSpace(int c) => switch (c) {
  0x85 ||
  0xA0 ||
  0x1680 ||
  0x2028 ||
  0x2029 ||
  0x202F ||
  0x205F ||
  0x3000 ||
  0xFEFF => true,
  _ => c >= 0x2000 && c <= 0x200A,
};

bool _isLetter(int c) =>
    (c >= 0x61 && c <= 0x7A) || (c >= 0x41 && c <= 0x5A) || c == 0x5F;

bool _isDigit(int c) => c >= 0x30 && c <= 0x39;

int _hashRange(String s, int start, int end) {
  int h = 0;
  for (int i = start; i < end; i++) {
    h = (h * 31 + s.codeUnitAt(i)) & 0x3fffffff;
  }
  return h;
}

class _WordTable {
  _WordTable(Set<String> words) : list = words.toList() {
    int size = 16;
    while (size < list.length * 2) {
      size *= 2;
    }
    mask = size - 1;
    slotOf = List<int>.filled(size, -1);
    hashes = <int>[for (final String w in list) _hashRange(w, 0, w.length)];
    for (int k = 0; k < list.length; k++) {
      int slot = hashes[k] & mask;
      while (slotOf[slot] != -1) {
        slot = (slot + 1) & mask;
      }
      slotOf[slot] = k;
    }
    seen = List<bool>.filled(list.length, false);
    remaining = list.length;
  }

  final List<String> list;
  late final int mask;
  late final List<int> slotOf;
  late final List<int> hashes;
  late final List<bool> seen;
  final Set<String> found = <String>{};
  int remaining = 0;

  void offer(String src, int start, int end, int h) {
    int slot = h & mask;
    int k = slotOf[slot];
    while (k != -1) {
      if (hashes[k] == h &&
          list[k].length == end - start &&
          src.startsWith(list[k], start)) {
        break;
      }
      slot = (slot + 1) & mask;
      k = slotOf[slot];
    }
    if (k == -1 || seen[k]) {
      return;
    }
    seen[k] = true;
    found.add(list[k]);
    remaining--;
  }
}

Set<String> findMemberNames(Iterable<String> sources, Set<String> keys) {
  final _WordTable table = _WordTable(keys);
  if (keys.isEmpty) {
    return table.found;
  }
  for (final String src in sources) {
    _offerMembers(table, src);
    if (table.remaining == 0) {
      break;
    }
  }
  return table.found;
}

void _offerMembers(_WordTable table, String src) {
  int dot = src.indexOf('.');
  while (dot >= 0) {
    dot = src.indexOf('.', _offerMemberAfter(table, src, dot));
  }
}

int _offerMemberAfter(_WordTable table, String src, int dot) {
  final int start = dot + 1;
  final int n = src.length;
  int h = 0;
  int k = start;
  while (k < n) {
    final int c = src.codeUnitAt(k);
    if (!(_isLetter(c) || _isDigit(c))) {
      break;
    }
    h = (h * 31 + c) & 0x3fffffff;
    k++;
  }
  if (k > start) {
    table.offer(src, start, k, h);
  }
  return k;
}

Set<String> findWords(Iterable<String> sources, Set<String> words) {
  final _WordTable table = _WordTable(words);
  if (words.isEmpty) {
    return table.found;
  }
  for (final String src in sources) {
    if (_scanLines(table, src)) {
      break;
    }
  }
  return table.found;
}

bool _scanLines(_WordTable table, String src) {
  final int n = src.length;
  int i = 0;
  while (i < n) {
    final int j = _skipBlanks(src, i, n);
    if (src.startsWith('//', j)) {
      i = _nextLineStart(src, j, n);
      continue;
    }
    final int lineEnd = _offerLine(table, src, i, n);
    if (table.remaining == 0) {
      return true;
    }
    i = lineEnd + 1;
  }
  return false;
}

int _skipBlanks(String src, int from, int n) {
  int j = from;
  while (j < n) {
    final int c = src.codeUnitAt(j);
    if (c == 0x0A || !_isTrimSpace(c)) {
      break;
    }
    j++;
  }
  return j;
}

int _nextLineStart(String src, int from, int n) {
  final int nl = src.indexOf('\n', from);
  return nl < 0 ? n : nl + 1;
}

int _offerLine(_WordTable table, String src, int from, int n) {
  int k = from;
  while (k < n) {
    final int c = src.codeUnitAt(k);
    if (c == 0x0A) {
      break;
    }
    k = _isLetter(c) ? _offerTokenAt(table, src, k, n) : k + 1;
  }
  return k;
}

int _offerTokenAt(_WordTable table, String src, int start, int n) {
  int h = 0;
  int end = start;
  while (end < n) {
    final int c = src.codeUnitAt(end);
    if (!(_isLetter(c) || _isDigit(c))) {
      break;
    }
    h = (h * 31 + c) & 0x3fffffff;
    end++;
  }
  table.offer(src, start, end, h);
  return end;
}
