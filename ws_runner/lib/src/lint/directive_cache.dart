import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/structure.dart';

int _tempCounter = 0;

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
          final Object? sha = value['sha1'];
          final Object? list = value['directives'];
          if (sha is! String || list is! List<dynamic>) {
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
            entries[e.key] = (sha, directives);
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
    final String sha = sha1.convert(utf8.encode(source)).toString();
    final (String, List<(String, int)>)? hit = _entries[path];
    if (hit != null && hit.$1 == sha) {
      return hit.$2;
    }
    final List<(String, int)> directives = <(String, int)>[
      for (final UriDirective d in directivesOf(parseDart(path, source)))
        (d.uri, d.line),
    ];
    _entries[path] = (sha, directives);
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
                  'sha1': e.value.$1,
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
