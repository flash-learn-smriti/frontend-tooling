import 'dart:convert';

final RegExp _placeholderPattern = RegExp(
  r'(?<![\w=])\{\s*([A-Za-z_]\w*)\s*[,}]',
);

/// The placeholder names of an ARB [message], such as `count` for
/// `{count}`, `{count, plural, ...}` and a nested `one{{count} deck}`; ICU
/// branch bodies like `one{deck}` are not placeholders.
Set<String> arbPlaceholders(String message) => <String>{
  for (final RegExpMatch match in _placeholderPattern.allMatches(message))
    match.group(1)!,
};

/// The package directory of an ARB [path]: the part before `/lib/l10n/`, or
/// null when [path] is not under one.
String? arbPackageDir(String path) {
  final int index = path.indexOf('/lib/l10n/');
  return index < 0 ? null : path.substring(0, index);
}

/// The sibling of an ARB [path]: `_en.arb` maps to `_bn.arb` and back; null
/// for any other path.
String? arbSibling(String path) {
  if (path.endsWith('_en.arb')) {
    return '${path.substring(0, path.length - 7)}_bn.arb';
  }
  if (path.endsWith('_bn.arb')) {
    return '${path.substring(0, path.length - 7)}_en.arb';
  }
  return null;
}

/// A parsed ARB file: its JSON object plus the raw text for key lines.
class ArbSource {
  ArbSource._(this.json, this._source);

  /// Parses [source]; null when it is invalid JSON or its root is not an
  /// object.
  static ArbSource? parse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      return null;
    }
    if (decoded is! Map<String, Object?>) {
      return null;
    }
    return ArbSource._(decoded, source);
  }

  /// The decoded top-level JSON object.
  final Map<String, Object?> json;

  final String _source;

  late final List<String> _lines = const LineSplitter().convert(_source);

  late final Map<String, int> _firstLines = _indexFirstLines();

  Map<String, int> _indexFirstLines() {
    final RegExp declaration = RegExp(r'^\s*"([^"\\]*)"\s*:');
    final Map<String, int> lines = <String, int>{};
    for (int i = 0; i < _lines.length; i++) {
      final RegExpMatch? match = declaration.firstMatch(_lines[i]);
      if (match != null) {
        lines.putIfAbsent(match.group(1)!, () => i + 1);
      }
    }
    return lines;
  }

  /// Message keys in file order: every top-level key not starting with `@`.
  late final List<String> keys = List<String>.unmodifiable(<String>[
    for (final String key in json.keys)
      if (!key.startsWith('@')) key,
  ]);

  /// The text of the message [key], or null when it is absent or not a
  /// string.
  String? message(String key) {
    final Object? value = json[key];
    return value is String ? value : null;
  }

  /// The 1-based line of the first line declaring [key], or 1 when none does.
  int lineOf(String key) {
    if (!key.contains('"') && !key.contains(r'\')) {
      return _firstLines[key] ?? 1;
    }
    final RegExp pattern = RegExp('^\\s*"${RegExp.escape(key)}"\\s*:');
    for (int i = 0; i < _lines.length; i++) {
      if (pattern.hasMatch(_lines[i])) {
        return i + 1;
      }
    }
    return 1;
  }
}
