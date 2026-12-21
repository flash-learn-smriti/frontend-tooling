import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/structure.dart';

int _tempCounter = 0;

String _contentKey(String source) {
  int a = 0x1cbf29ce484222;
  int b = 0x19e3779b97f4a7;
  for (int i = 0; i < source.length; i++) {
    final int c = source.codeUnitAt(i);
    a = (a ^ c) * 0x100000001b3;
    b = (b + c) * 0x1545f4914f6cdd;
    b ^= b >>> 29;
  }
  return '${source.length}:${a.toRadixString(16)}:${b.toRadixString(16)}';
}

DirectiveCache? openDirectiveCache(String root) {
  final String hash = Platform.environment['WS_BUILD_HASH'] ?? '';
  if (hash.isEmpty) {
    return null;
  }
  return DirectiveCache.open(
    p.join(
      root,
      '.dart_tool',
      'ws_runner',
      'cache',
      hash,
      'pure_entry_directives.json',
    ),
  );
}

class DirectiveCache {
  DirectiveCache._(this._file, this._entries);

  final String _file;
  final Map<String, (String, List<(String, int)>)> _entries;
  bool _dirty = false;

  static DirectiveCache? open(String file) {
    _pruneSiblings(file);
    final Map<String, (String, List<(String, int)>)> entries =
        <String, (String, List<(String, int)>)>{};
    try {
      final Object? json = jsonDecode(File(file).readAsStringSync());
      if (json is Map<String, dynamic>) {
        for (final MapEntry<String, dynamic> e in json.entries) {
          final Object? value = e.value;
          if (value is! Map<String, dynamic>) {
            continue;
          }
          final Object? key = value['hash'];
          final Object? list = value['directives'];
          if (key is! String || list is! List<dynamic>) {
            continue;
          }
          final List<(String, int)> directives = <(String, int)>[];
          bool ok = true;
          for (final Object? item in list) {
            if (item is List<dynamic> &&
                item.length == 2 &&
                item[0] is String &&
                item[1] is int) {
              directives.add((item[0] as String, item[1] as int));
            } else {
              ok = false;
              break;
            }
          }
          if (ok) {
            entries[e.key] = (key, directives);
          }
        }
      }
    } on Object {
      entries.clear();
    }
    return DirectiveCache._(file, entries);
  }

  static void _pruneSiblings(String file) {
    try {
      final Directory own = File(file).parent;
      final Directory parent = own.parent;
      if (!parent.existsSync()) {
        return;
      }
      for (final FileSystemEntity e in parent.listSync()) {
        if (e is Directory && p.normalize(e.path) != p.normalize(own.path)) {
          try {
            e.deleteSync(recursive: true);
          } on Object {
            continue;
          }
        }
      }
    } on Object {
      return;
    }
  }

  List<(String, int)> directivesFor(String path, String source) {
    final String key = _contentKey(source);
    final (String, List<(String, int)>)? hit = _entries[path];
    if (hit != null && hit.$1 == key) {
      return hit.$2;
    }
    final List<(String, int)> directives = <(String, int)>[
      for (final UriDirective d in directivesOf(parseDart(path, source)))
        (d.uri, d.line),
    ];
    _entries[path] = (key, directives);
    _dirty = true;
    return directives;
  }

  void retainWhere(bool Function(String path) keep) {
    final int before = _entries.length;
    _entries.removeWhere((String path, _) => !keep(path));
    if (_entries.length != before) {
      _dirty = true;
    }
  }

  void save() {
    if (!_dirty) {
      return;
    }
    try {
      File(_file).parent.createSync(recursive: true);
      final File temp = File('$_file.$pid.${_tempCounter++}.tmp');
      try {
        temp
          ..writeAsStringSync(
            jsonEncode(<String, Object>{
              for (final MapEntry<String, (String, List<(String, int)>)> e
                  in _entries.entries)
                e.key: <String, Object>{
                  'hash': e.value.$1,
                  'directives': <List<Object>>[
                    for (final (String, int) d in e.value.$2)
                      <Object>[d.$1, d.$2],
                  ],
                },
            }),
          )
          ..renameSync(_file);
        _dirty = false;
      } on Object {
        if (temp.existsSync()) {
          temp.deleteSync();
        }
        rethrow;
      }
    } on Object {
      return;
    }
  }
}
