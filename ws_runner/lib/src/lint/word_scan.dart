bool _isTrimSpace(int c) =>
    (c >= 0x09 && c <= 0x0D) ||
    c == 0x20 ||
    c == 0x85 ||
    c == 0xA0 ||
    c == 0x1680 ||
    (c >= 0x2000 && c <= 0x200A) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202F ||
    c == 0x205F ||
    c == 0x3000 ||
    c == 0xFEFF;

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
    while (true) {
      final int k = slotOf[slot];
      if (k == -1) {
        return;
      }
      if (hashes[k] == h) {
        final String w = list[k];
        if (w.length == end - start && src.startsWith(w, start)) {
          if (!seen[k]) {
            seen[k] = true;
            found.add(w);
            remaining--;
          }
          return;
        }
      }
      slot = (slot + 1) & mask;
    }
  }
}

Set<String> findMemberNames(Iterable<String> sources, Set<String> keys) {
  final _WordTable table = _WordTable(keys);
  if (keys.isEmpty) {
    return table.found;
  }
  for (final String src in sources) {
    final int n = src.length;
    int dot = src.indexOf('.');
    while (dot >= 0) {
      int k = dot + 1;
      int h = 0;
      while (k < n) {
        final int c = src.codeUnitAt(k);
        if (_isLetter(c) || _isDigit(c)) {
          h = (h * 31 + c) & 0x3fffffff;
          k++;
        } else {
          break;
        }
      }
      if (k > dot + 1) {
        table.offer(src, dot + 1, k, h);
      }
      dot = src.indexOf('.', k);
    }
    if (table.remaining == 0) {
      break;
    }
  }
  return table.found;
}

Set<String> findWords(Iterable<String> sources, Set<String> words) {
  final _WordTable table = _WordTable(words);
  if (words.isEmpty) {
    return table.found;
  }
  for (final String src in sources) {
    final int n = src.length;
    int i = 0;
    while (i < n) {
      int j = i;
      while (j < n) {
        final int c = src.codeUnitAt(j);
        if (c == 0x0A || !_isTrimSpace(c)) {
          break;
        }
        j++;
      }
      if (src.startsWith('//', j)) {
        final int nl = src.indexOf('\n', j);
        i = nl < 0 ? n : nl + 1;
        continue;
      }
      int start = -1;
      int h = 0;
      int k = i;
      for (; k < n; k++) {
        final int c = src.codeUnitAt(k);
        if (c == 0x0A) {
          break;
        }
        if (_isLetter(c)) {
          if (start < 0) {
            start = k;
            h = 0;
          }
          h = (h * 31 + c) & 0x3fffffff;
        } else if (_isDigit(c)) {
          if (start >= 0) {
            h = (h * 31 + c) & 0x3fffffff;
          }
        } else if (start >= 0) {
          table.offer(src, start, k, h);
          start = -1;
        }
      }
      if (start >= 0) {
        table.offer(src, start, k, h);
      }
      if (table.remaining == 0) {
        return table.found;
      }
      i = k + 1;
    }
  }
  return table.found;
}
