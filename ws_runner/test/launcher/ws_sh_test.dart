@TestOn('linux')
library;

import 'dart:io';

import 'package:test/test.dart';

const String _kStubDart = r'''#!/usr/bin/env bash
printf '%s\n' "$*" >> "$STUB_LOG"
case "$1" in
  --version)
    echo "Dart SDK version: stub"
    ;;
  compile)
    out=""
    prev=""
    for a in "$@"; do
      if [ "$prev" = "-o" ]; then out="$a"; fi
      prev="$a"
    done
    if [ -n "$STUB_COMPILE_FAIL" ]; then
      exit 1
    fi
    if [ -n "$STUB_MUTATE_FILE" ]; then
      echo 'var mutated = 1;' >> "$STUB_MUTATE_FILE"
    fi
    printf '#!/usr/bin/env bash\necho "exe:$*"\necho "$WS_BUILD_HASH" > "$STUB_HASH_FILE"\nexit 3\n' > "$out"
    chmod +x "$out"
    ;;
  run)
    shift
    echo "run:$*"
    echo "$WS_BUILD_HASH" > "$STUB_HASH_FILE"
    exit 4
    ;;
esac
''';

const String _kStubDetach = r'''#!/usr/bin/env bash
printf '%s\n' "$(basename "$0")" >> "$STUB_DETACH_LOG"
exec "$@"
''';

late Directory _tmp;
late String _root;
late String _log;
late String _hashFile;

String get _binDir => '$_root/.dart_tool/ws_runner/bin';

ProcessResult _ws(
  List<String> args, {
  Map<String, String> env = const <String, String>{},
}) {
  return Process.runSync(
    '$_root/tool/ws_runner/ws.sh',
    args,
    workingDirectory: _tmp.path,
    environment: <String, String>{
      'PATH': '${_tmp.path}/stubbin:${Platform.environment['PATH']}',
      'STUB_LOG': _log,
      'STUB_HASH_FILE': _hashFile,
      ...env,
    },
  );
}

List<String> _dartCalls() {
  final File f = File(_log);
  return f.existsSync() ? f.readAsLinesSync() : <String>[];
}

int _compiles() =>
    _dartCalls().where((String l) => l.startsWith('compile')).length;

List<String> _exes() {
  final Directory d = Directory(_binDir);
  if (!d.existsSync()) {
    return <String>[];
  }
  return d
      .listSync()
      .map(
        (FileSystemEntity e) =>
            e.uri.pathSegments.where((String s) => s.isNotEmpty).last,
      )
      .where((String n) => n.startsWith('ws-'))
      .toList();
}

// lint-allow: smriti/test-mirror — tests the ws.sh launcher script, which has no lib file
void main() {
  setUp(() {
    _tmp = Directory.systemTemp.createTempSync('ws_sh_test');
    _root = '${_tmp.path}/root';
    _log = '${_tmp.path}/dart.log';
    _hashFile = '${_tmp.path}/hash.txt';
    Directory('$_root/tool/ws_runner/bin').createSync(recursive: true);
    Directory('$_root/tool/ws_runner/lib').createSync(recursive: true);
    Directory('$_root/.dart_tool').createSync();
    File('$_root/tool/ws_runner/pubspec.yaml').writeAsStringSync('name: x\n');
    File('$_root/tool/ws_runner/bin/ws.dart')
        .writeAsStringSync('void main() {}\n');
    File('$_root/tool/ws_runner/lib/a.dart').writeAsStringSync('var a = 1;\n');
    File('$_root/pubspec.lock').writeAsStringSync('packages: {}\n');
    File('$_root/.dart_tool/package_config.json').writeAsStringSync('{}\n');
    File('${Directory.current.path}/ws.sh')
        .copySync('$_root/tool/ws_runner/ws.sh');
    Process.runSync('chmod', <String>['+x', '$_root/tool/ws_runner/ws.sh']);
    Directory('${_tmp.path}/stubbin').createSync();
    File('${_tmp.path}/stubbin/dart').writeAsStringSync(_kStubDart);
    Process.runSync('chmod', <String>['+x', '${_tmp.path}/stubbin/dart']);
  });

  tearDown(() => _tmp.deleteSync(recursive: true));

  group('fallback to dart run', () {
    test('WS_AOT_BUILD=0 runs dart run with absolute path and args intact', () {
      final ProcessResult r = _ws(
        <String>['lint', '--file', 'a b.dart'],
        env: <String, String>{'WS_AOT_BUILD': '0'},
      );
      expect(r.exitCode, 4);
      expect(
        r.stdout,
        'run:$_root/tool/ws_runner/bin/ws.dart lint --file a b.dart\n',
      );
      expect(_compiles(), 0);
      expect(_exes(), isEmpty);
    });

    test('WS_BUILD_HASH is exported to the fallback', () {
      _ws(<String>['lint'], env: <String, String>{'WS_AOT_BUILD': '0'});
      expect(File(_hashFile).readAsStringSync().trim(), isNotEmpty);
    });

    test('works from a different cwd than the root', () {
      final ProcessResult r = _ws(
        <String>['x'],
        env: <String, String>{'WS_AOT_BUILD': '0'},
      );
      expect(r.stdout, contains('$_root/tool/ws_runner/bin/ws.dart x'));
    });

    test('failing compile leaves no ws-* file and falls back', () {
      final ProcessResult r = _ws(
        <String>['lint', '--file', 'x'],
        env: <String, String>{'WS_AOT_BUILD': 'sync', 'STUB_COMPILE_FAIL': '1'},
      );
      expect(r.exitCode, 4);
      expect(r.stdout, contains('run:'));
      expect(_exes(), isEmpty);
      final Iterable<FileSystemEntity> leftovers = Directory(_binDir)
          .listSync()
          .where((FileSystemEntity e) => e.path.contains('.tmp.'));
      expect(leftovers, isEmpty);
      expect(Directory('$_binDir/.lock').existsSync(), isFalse);
    });

    test('sources changing during the compile are never installed', () {
      final ProcessResult r = _ws(
        <String>['lint'],
        env: <String, String>{
          'WS_AOT_BUILD': 'sync',
          'STUB_MUTATE_FILE': '$_root/tool/ws_runner/lib/a.dart',
        },
      );
      expect(_compiles(), 1);
      expect(_exes(), isEmpty);
      expect(r.exitCode, 4);
      expect(r.stdout, contains('run:'));
      final Iterable<FileSystemEntity> leftovers = Directory(_binDir)
          .listSync()
          .where((FileSystemEntity e) => e.path.contains('.tmp.'));
      expect(leftovers, isEmpty);
      expect(Directory('$_binDir/.lock').existsSync(), isFalse);
    });

    test('an exe that cannot be launched falls back to dart run', () {
      _ws(<String>['lint'], env: <String, String>{'WS_AOT_BUILD': 'sync'});
      File('$_binDir/${_exes().single}')
          .writeAsStringSync('#!/nonexistent/interpreter\n');
      final ProcessResult r = _ws(
        <String>['lint', '--file', 'x'],
        env: <String, String>{'WS_AOT_BUILD': '0'},
      );
      expect(r.exitCode, 4);
      expect(r.stdout, 'run:$_root/tool/ws_runner/bin/ws.dart lint --file x\n');
    });

    test('a held fresh lock means no compile is started', () {
      Directory('$_binDir/.lock').createSync(recursive: true);
      final ProcessResult r = _ws(
        <String>['lint'],
        env: <String, String>{'WS_AOT_BUILD': 'sync'},
      );
      expect(r.exitCode, 4);
      expect(_compiles(), 0);
      expect(Directory('$_binDir/.lock').existsSync(), isTrue);
    });
  });

  group('sync build', () {
    test('builds then runs the exe with args and exports WS_BUILD_HASH', () {
      final ProcessResult r = _ws(
        <String>['lint', '--file', 'x'],
        env: <String, String>{'WS_AOT_BUILD': 'sync'},
      );
      expect(r.exitCode, 3);
      expect(r.stdout, 'exe:lint --file x\n');
      expect(_compiles(), 1);
      final List<String> exes = _exes();
      expect(exes, hasLength(1));
      expect(exes.single, startsWith('ws-'));
      expect(
        File(_hashFile).readAsStringSync().trim(),
        exes.single.substring(3),
      );
      expect(Directory('$_binDir/.lock').existsSync(), isFalse);
    });

    test('a second call runs the exe without compiling again', () {
      _ws(<String>['lint'], env: <String, String>{'WS_AOT_BUILD': 'sync'});
      final ProcessResult r = _ws(
        <String>['lint', '--file', 'y'],
        env: <String, String>{'WS_AOT_BUILD': 'sync'},
      );
      expect(r.exitCode, 3);
      expect(r.stdout, 'exe:lint --file y\n');
      expect(_compiles(), 1);
    });

    test('second call with WS_AOT_BUILD=0 still uses the matching exe', () {
      _ws(<String>['lint'], env: <String, String>{'WS_AOT_BUILD': 'sync'});
      final ProcessResult r = _ws(
        <String>['lint'],
        env: <String, String>{'WS_AOT_BUILD': '0'},
      );
      expect(r.exitCode, 3);
    });

    test('editing lib changes the key, rebuilds and removes the old exe', () {
      _ws(<String>['lint'], env: <String, String>{'WS_AOT_BUILD': 'sync'});
      final String old = _exes().single;
      File('$_root/tool/ws_runner/lib/a.dart')
          .writeAsStringSync('var a = 2;\n');
      final ProcessResult r = _ws(
        <String>['lint'],
        env: <String, String>{'WS_AOT_BUILD': '0'},
      );
      expect(r.exitCode, 4, reason: 'stale exe must never run');
      _ws(<String>['lint'], env: <String, String>{'WS_AOT_BUILD': 'sync'});
      expect(_compiles(), 2);
      final List<String> now = _exes();
      expect(now, hasLength(1));
      expect(now.single, isNot(old));
    });

    test('editing pubspec.lock changes the key', () {
      _ws(<String>['lint'], env: <String, String>{'WS_AOT_BUILD': 'sync'});
      File('$_root/pubspec.lock').writeAsStringSync('packages: {a: 1}\n');
      final ProcessResult r = _ws(
        <String>['lint'],
        env: <String, String>{'WS_AOT_BUILD': '0'},
      );
      expect(r.exitCode, 4);
    });
  });

  group('background build', () {
    test('default mode returns via dart run without waiting on the build', () {
      final ProcessResult r = _ws(<String>['lint', '--file', 'x']);
      expect(r.exitCode, 4);
      expect(r.stdout, contains('run:'));
      final DateTime deadline = DateTime.now().add(const Duration(seconds: 10));
      while (_exes().isEmpty && DateTime.now().isBefore(deadline)) {
        // lint-allow: smriti/wall-clock-wait — polls for the detached background build to finish
        sleep(const Duration(milliseconds: 100));
      }
      expect(_exes(), hasLength(1));
      final ProcessResult r2 = _ws(<String>['lint']);
      expect(r2.exitCode, 3);
    });

    test('the background build is started via setsid or nohup', () {
      final String detachLog = '${_tmp.path}/detach.log';
      for (final String n in <String>['setsid', 'nohup']) {
        File('${_tmp.path}/stubbin/$n').writeAsStringSync(_kStubDetach);
        Process.runSync('chmod', <String>['+x', '${_tmp.path}/stubbin/$n']);
      }
      _ws(
        <String>['lint'],
        env: <String, String>{'STUB_DETACH_LOG': detachLog},
      );
      final DateTime deadline = DateTime.now().add(const Duration(seconds: 10));
      while (_exes().isEmpty && DateTime.now().isBefore(deadline)) {
        // lint-allow: smriti/wall-clock-wait — polls for the detached background build to finish
        sleep(const Duration(milliseconds: 100));
      }
      expect(_exes(), hasLength(1));
      expect(File(detachLog).existsSync(), isTrue);
      expect(File(detachLog).readAsLinesSync().first, anyOf('setsid', 'nohup'));
    });
  });
}
