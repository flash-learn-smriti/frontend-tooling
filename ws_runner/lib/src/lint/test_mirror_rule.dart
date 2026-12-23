import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

final RegExp _test = RegExp(
  r'^((?:apps|packages|tool)/[^/]+)/test/(.+)_test\.dart$',
);
final RegExp _lib = RegExp(r'^(apps|packages|tool)/[^/]+/lib/.+\.dart$');
final RegExp _main = RegExp(
  r'^[ \t]*(?:Future<void>|void)\s+main\s*\(',
  multiLine: true,
);
final RegExp _exempt = RegExp(
  r'(^|/)(support|goldens?|helpers|harness|e2e|integration|drift|boundary)/|_golden$',
);

/// `smriti/test-mirror`: `test/<path>_test.dart` mirrors an existing
/// `lib/src/<path>.dart` or `lib/<path>.dart`. A test split in parts,
/// `<name>_<part>_test.dart`, mirrors `<name>.dart` or a `<name>/`
/// directory. Exempt: tests beside a multi-part bloc (a directory mirroring
/// one with `bloc.dart` or `cubit.dart`), goldens, and the `support/`,
/// `helpers/`, `harness/`, `e2e/`, `integration/`, `drift/` (schema
/// migration) and `boundary/` directories. Reported at `main`, where a
/// `lint-allow` can name the reason a cross-cutting test has no single file
/// to mirror.
class TestMirrorRule extends LintRule {
  Set<String> _libs = const <String>{};
  Set<String> _blocDirs = const <String>{};

  @override
  String get id => 'smriti/test-mirror';

  @override
  String get guide => testLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/test-mirror',
    'mirrors no lib file',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => _test.hasMatch(path) || _lib.hasMatch(path);

  @override
  bool reportsOn(String path) => _test.hasMatch(path);

  @override
  void prepare(Map<String, String> sources) {
    _libs = <String>{};
    _blocDirs = <String>{};
    for (final String path in sources.keys) {
      if (!_lib.hasMatch(path)) {
        continue;
      }
      _libs.add(path);
      final String base = p.posix.basename(path);
      if (base == 'bloc.dart' || base == 'cubit.dart') {
        _blocDirs.add(p.posix.dirname(path));
      }
      for (
        String d = p.posix.dirname(path);
        d.contains('/lib/');
        d = p.posix.dirname(d)
      ) {
        _libs.add('$d/');
      }
    }
  }

  /// The `lib/` files a test at `<member>/test/<rest>_test.dart` may mirror,
  /// most specific first.
  static List<String> candidates(String member, String rest) {
    final String dir = p.posix.dirname(rest);
    final List<String> parts = p.posix.basename(rest).split('_');
    final List<String> out = <String>[];
    for (int n = parts.length; n >= 1; n--) {
      final String stem = parts.take(n).join('_');
      final String rel = dir == '.' ? stem : '$dir/$stem';
      final String noSrc = rel.startsWith('src/') ? rel.substring(4) : rel;
      out
        ..add('$member/lib/src/$noSrc.dart')
        ..add('$member/lib/$rel.dart')
        ..add('$member/lib/src/$noSrc/')
        ..add('$member/lib/$rel/');
    }
    return out;
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final RegExpMatch? m = _test.firstMatch(path);
    if (m == null || _exempt.hasMatch(m.group(2)!)) {
      return const <LintViolation>[];
    }
    final String member = m.group(1)!;
    final String rest = m.group(2)!;
    final List<String> want = candidates(member, rest);
    final String dir = p.posix.dirname(rest);
    final String dirNoSrc = dir.startsWith('src/') ? dir.substring(4) : dir;
    if (want.any(_libs.contains) ||
        _blocDirs.contains('$member/lib/src/$dirNoSrc') ||
        _blocDirs.contains('$member/lib/$dir')) {
      return const <LintViolation>[];
    }
    final RegExpMatch? main = _main.firstMatch(source);
    final int line = main == null
        ? 1
        : '\n'.allMatches(source.substring(0, main.start)).length + 1;
    return <LintViolation>[
      violation(
        path,
        line,
        'mirrors no lib file; expected `${want.first}` — move the test '
        'beside the code it covers, or into test/support/ if it is a helper',
      ),
    ];
  }
}
