import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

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

DirectiveCache? openDirectiveCache(
  String root, {
  HostFiles files = const IoHostFiles(),
}) {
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
    files: files,
  );
}

typedef _Entry = (String, List<(String, int)>);

class DirectiveCache {
  DirectiveCache._(this._file, this._entries, this.files);

  final String _file;
  final Map<String, _Entry> _entries;
  final HostFiles files;
  bool _dirty = false;

  static DirectiveCache? open(
    String file, {
    HostFiles files = const IoHostFiles(),
  }) {
    _pruneSiblings(file, files);
    return DirectiveCache._(file, _readEntries(file, files), files);
  }

  static Map<String, _Entry> _readEntries(String file, HostFiles files) {
    try {
      final Object? json = jsonDecode(files.file(file).readAsStringSync());
      return json is Map<String, dynamic>
          ? _parseEntries(json)
          : <String, _Entry>{};
    } on Object {
      return <String, _Entry>{};
    }
  }

  static Map<String, _Entry> _parseEntries(Map<String, dynamic> json) {
    final Map<String, _Entry> entries = <String, _Entry>{};
    for (final MapEntry<String, dynamic> e in json.entries) {
      final _Entry? entry = _parseEntry(e.value);
      if (entry != null) {
        entries[e.key] = entry;
      }
    }
    return entries;
  }

  static _Entry? _parseEntry(Object? value) {
    if (value is! Map<String, dynamic>) {
      return null;
    }
    final Object? key = value['hash'];
    final Object? list = value['directives'];
    if (key is! String || list is! List<dynamic>) {
      return null;
    }
    final List<(String, int)>? directives = _parseDirectives(list);
    return directives == null ? null : (key, directives);
  }

  static List<(String, int)>? _parseDirectives(List<dynamic> list) {
    final List<(String, int)> directives = <(String, int)>[];
    for (final Object? item in list) {
      final (String, int)? directive = _parseDirective(item);
      if (directive == null) {
        return null;
      }
      directives.add(directive);
    }
    return directives;
  }

  static (String, int)? _parseDirective(Object? item) {
    if (item is! List<dynamic> || item.length != 2) {
      return null;
    }
    final Object? uri = item[0];
    final Object? line = item[1];
    if (uri is! String || line is! int) {
      return null;
    }
    return (uri, line);
  }

  static void _pruneSiblings(String file, HostFiles files) {
    try {
      final Directory own = files.file(file).parent;
      final Directory parent = own.parent;
      if (!parent.existsSync()) {
        return;
      }
      final String ownPath = p.normalize(own.path);
      for (final FileSystemEntity e in parent.listSync()) {
        if (e is Directory && p.normalize(e.path) != ownPath) {
          _deleteQuietly(e);
        }
      }
    } on Object {
      return;
    }
  }

  static void _deleteQuietly(Directory dir) {
    try {
      dir.deleteSync(recursive: true);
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
      files.file(_file).parent.createSync(recursive: true);
      _writeAtomically();
      _dirty = false;
    } on Object {
      return;
    }
  }

  void _writeAtomically() {
    final Directory temp = files
        .directory(p.dirname(_file))
        .createTempSync('.${p.basename(_file)}.');
    try {
      files.file(p.join(temp.path, p.basename(_file)))
        ..writeAsStringSync(jsonEncode(_encode()))
        ..renameSync(_file);
    } finally {
      temp.deleteSync(recursive: true);
    }
  }

  Map<String, Object> _encode() => <String, Object>{
    for (final MapEntry<String, _Entry> e in _entries.entries)
      e.key: _encodeEntry(e.value),
  };

  static Map<String, Object> _encodeEntry(_Entry entry) => <String, Object>{
    'hash': entry.$1,
    'directives': <List<Object>>[
      for (final (String, int) d in entry.$2) <Object>[d.$1, d.$2],
    ],
  };
}
