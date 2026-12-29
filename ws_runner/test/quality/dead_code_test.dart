import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:ws_runner/src/commands/quality_command.dart';
import 'package:ws_runner/src/io/io_host_files.dart';
import 'package:ws_runner/src/quality/context.dart';
import 'package:ws_runner/src/quality/dead_code.dart';
import 'package:ws_runner/src/workspace/host_files.dart';

class _RecordingHostFiles implements HostFiles {
  final List<String> paths = <String>[];

  @override
  File file(String path) {
    paths.add(path);
    return const IoHostFiles().file(path);
  }

  @override
  Directory directory(String path) => const IoHostFiles().directory(path);
}

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('ws-dead-code-'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<(int, String, String)> scan(
    Map<String, String> files, {
    List<String> targets = const <String>[],
  }) async {
    for (final MapEntry<String, String> entry in files.entries) {
      File('${root.path}/${entry.key}')
        ..createSync(recursive: true)
        ..writeAsStringSync(entry.value);
    }
    final StringBuffer out = StringBuffer();
    final StringBuffer err = StringBuffer();
    final int status = await runQuality(
      root.path,
      out: out,
      err: err,
      rules: <String>['dead-code'],
      files: targets,
    );
    return (status, out.toString(), err.toString());
  }

  test(
    'resolves typed receivers, shadowing, private edges and dead cycles',
    () async {
      final (int status, String out, String err) = await scan(<String, String>{
        'lib/main.dart': '''
class First { void run() { _helper(); } }
class Second { void run() { orphan(); } }
void _helper() { used(); }
void used() {}
void orphan() {}
void shadowed() {}
void cycleA() { cycleB(); }
void cycleB() { cycleA(); }
void main() {
  final First first = First();
  first.run();
  Second();
  void shadowed() {}
  shadowed();
}
''',
      });
      expect(status, 1, reason: err);
      expect(
        out
            .trim()
            .split('\n')
            .map((String line) => line.split('Unused declaration ').last),
        <String>['Second.run', 'orphan', 'shadowed', 'cycleA', 'cycleB'],
      );
    },
  );

  test(
    'uses real re-exports, aliases, parts and constructor tearoffs',
    () async {
      final (int status, String out, String err) = await scan(
        <String, String>{
          'lib/main.dart': '''
import 'barrel.dart' as barrel;
import 'other.dart' as other;
void main() { print(barrel.Factory.new); other.run(); }
''',
          'lib/barrel.dart': "export 'api.dart' show Factory;",
          'lib/api.dart': '''
part 'factory.dart';
int provideConfig() => 1;
int orphan() => 2;
''',
          'lib/factory.dart': '''
part of 'api.dart';
final int _config = provideConfig();
class _FactoryBase {
  int get value => _config;
}
class Factory extends _FactoryBase {}
''',
          'lib/other.dart': 'void run() {}',
        },
        targets: <String>['lib/api.dart'],
      );
      expect(status, 1, reason: err);
      expect(
        out.trim(),
        'dead-code: lib/api.dart:3: Unused declaration orphan',
      );
    },
  );

  test(
    'retains interface dispatch, dynamic calls, entry points and operators',
    () async {
      final (int status, String out, String err) = await scan(<String, String>{
        'lib/main.dart': '''
abstract class Port { void send(); }
class Base { void send() { deliver(); } }
class Impl extends Base implements Port {}
class Service {
  int operator [](int key) => lookup();
  void notify() {}
}
int lookup() => 0;
void deliver() {}
const String _nativeEntry = 'vm:entry-point';
@pragma(_nativeEntry) void initialize() {}
void dispatch(Port port, dynamic value) {
  port.send();
  value.notify();
}
void main() {
  dispatch(Impl(), Service());
  print(Service()[0]);
}
''',
      });
      expect(status, 0, reason: '$err$out');
      expect(out, isEmpty);
    },
  );

  test(
    'reports rootless libraries rather than silently skipping them',
    () async {
      final (int status, String out, String err) = await scan(<String, String>{
        'pkg/lib/api.dart': 'void unused() {}',
      });
      expect(status, 1, reason: err);
      expect(
        out.trim(),
        'dead-code: pkg/lib/api.dart:1: Unused declaration unused',
      );
    },
  );

  test('resolution errors in untargeted callers make the scan fail', () async {
    final (int status, String out, String err) = await scan(
      <String, String>{
        'lib/api.dart': 'void unused() {}',
        'tool/use.dart':
            "import 'package:missing/api.dart'; void main() { unused(); }",
      },
      targets: <String>['lib/api.dart'],
    );
    expect(status, 2);
    expect(out, isEmpty);
    expect(err, contains('dead-code: tool/use.dart:1:'));
  });

  test(
    'keeps every conditional branch and still finds other dead code',
    () async {
      final (int status, String out, String err) = await scan(<String, String>{
        'lib/main.dart': '''
import 'stub.dart' if (dart.library.io) 'native.dart' if (dart.library.js_interop) 'web.dart' show run, Runner;
void main() { run(); }
void orphan() {}
''',
        'lib/stub.dart': 'void run() {} class Runner { void go() {} }',
        'lib/native.dart': "export 'native_impl.dart';",
        'lib/native_impl.dart': 'void run() {} class Runner { void go() {} }',
        'lib/web.dart': 'void run() => helper(); void helper() {} class Runner { void go() {} } void hidden() {}',
      });
      expect(status, 1, reason: err);
      expect(
        out
            .trim()
            .split('\n')
            .map((String line) => line.split('Unused declaration ').last),
        <String>['orphan', 'hidden'],
      );
    },
  );

  test('a missing conditional branch makes the scan fail', () async {
    final (int status, String out, String err) = await scan(<String, String>{
      'lib/main.dart': '''
import 'stub.dart' if (dart.library.js_interop) 'missing.dart';
void main() { run(); }
''',
      'lib/stub.dart': 'void run() {}',
    });
    expect(status, 2);
    expect(out, isEmpty);
    expect(err, contains('dead-code: lib/main.dart'));
  });

  test('retains toJson, which jsonEncode calls implicitly', () async {
    final (int status, String out, String err) = await scan(<String, String>{
      'lib/main.dart': '''
import 'dart:convert';
class Model { Map<String, Object?> toJson() => <String, Object?>{}; }
void main() { print(jsonEncode(Model())); }
''',
    });
    expect(status, 0, reason: '$err$out');
  });

  test('retains members reached through dynamic property accesses', () async {
    final (int status, String out, String err) = await scan(<String, String>{
      'lib/main.dart': '''
class Box {
  int get size => 1;
  int get weight => 2;
}
dynamic makeBox() => Box();
void main() {
  dynamic value = Box();
  print(value.size);
  print(makeBox().weight);
}
''',
    });
    expect(status, 0, reason: '$err$out');
    expect(out, isEmpty);
  });

  test(
    'retains index operators used only through compound assignment',
    () async {
      final (int status, String out, String err) = await scan(<String, String>{
        'lib/main.dart': '''
class Grid {
  int operator [](int index) => index;
  void operator []=(int index, int value) {}
}
void main() {
  final Grid grid = Grid();
  grid[0] += 1;
}
''',
      });
      expect(status, 0, reason: '$err$out');
      expect(out, isEmpty);
    },
  );

  test(
    'reads conditional branch files through the injected HostFiles',
    () async {
      File('${root.path}/lib/main.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          "import 'stub.dart' if (dart.library.io) 'native.dart';\nvoid main() {}\n",
        );
      File('${root.path}/lib/stub.dart').writeAsStringSync('void run() {}');
      File('${root.path}/lib/native.dart').writeAsStringSync('void run() {}');
      final _RecordingHostFiles files = _RecordingHostFiles();
      final QualityContext context = QualityContext(<String, String>{
        'lib/main.dart': '',
      });

      await checkDeadCode(
        context,
        root: root.path,
        inputs: <String, bool>{'lib/main.dart': true},
        files: files,
      );

      expect(files.paths, contains(endsWith('lib/native.dart')));
    },
  );

  test('finds the Dart SDK through the injected HostFiles', () async {
    File('${root.path}/lib/main.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('void main() {}\n');
    final _RecordingHostFiles files = _RecordingHostFiles();
    final QualityContext context = QualityContext(<String, String>{
      'lib/main.dart': '',
    });

    await checkDeadCode(
      context,
      root: root.path,
      inputs: <String, bool>{'lib/main.dart': true},
      files: files,
    );

    expect(
      files.paths,
      contains(
        endsWith(
          p.join(
            'lib',
            '_internal',
            'sdk_library_metadata',
            'lib',
            'libraries.dart',
          ),
        ),
      ),
    );
  });

  test('retains getters referenced only by object patterns', () async {
    final (int status, String out, String err) = await scan(<String, String>{
      'lib/main.dart': '''
class Pair {
  int get first => 1;
}
void main() {
  final Object value = Pair();
  if (value case Pair(first: var first)) {
    print(first);
  }
}
''',
    });
    expect(status, 0, reason: '$err$out');
    expect(out, isEmpty);
  });
}
