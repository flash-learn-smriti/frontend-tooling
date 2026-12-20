import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/host/host_layout.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_doubles.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

String _member(String path) => path.split('/').take(2).join('/');

/// `smriti/duplicate-test-double`: a test does not redeclare a shared test
/// double.
// ponytail: types are matched by their written name (two same-named types need
// a lint-allow), a double with its own members counts as a different double,
// and copies with no shared declaration are not reported.
class DuplicateTestDoubleRule extends LintRule {
  // ignore: prefer_initializing_formals
  DuplicateTestDoubleRule({String? testSupport}) : _testSupport = testSupport;

  final String? _testSupport;
  final Map<(String, String), (String, TestDouble)> _shared =
      <(String, String), (String, TestDouble)>{};

  bool _isShared(String path) =>
      path.startsWith('$_testSupport/lib/') ||
      HostLayout.memberTestSupport.hasMatch(path);

  @override
  String get id => 'smriti/duplicate-test-double';

  @override
  String get guide => testLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/duplicate-test-double',
    'redeclare a shared double',
    'mocks or factories',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) =>
      _testSupport != null &&
      (isTestSource(path) || path.startsWith('$_testSupport/lib/'));

  @override
  bool reportsOn(String path) => isTestSource(path);

  @override
  bool mayReport(String path, String source) =>
      source.contains('implements') &&
      (source.contains('Mock') || source.contains('Fake'));

  @override
  void prepare(Map<String, String> sources) {
    _shared.clear();
    final List<String> paths = sources.keys.where(_isShared).toList()..sort();
    for (final String path in paths) {
      final String source = sources[path]!;
      if (!mayReport(path, source)) {
        continue;
      }
      final CompilationUnit unit = parseString(
        content: source,
        path: path,
        throwIfDiagnostics: false,
      ).unit;
      for (final TestDouble d in testDoubles(unit)) {
        if (!d.name.startsWith('_') && !d.hasMembers) {
          _shared.putIfAbsent((_member(path), d.doubles), () => (path, d));
        }
      }
    }
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    final List<LintViolation> found = <LintViolation>[];
    for (final TestDouble d in testDoubles(unit!)) {
      final (String, TestDouble)? canonical =
          _shared[(_member(path), d.doubles)] ??
          _shared[(_testSupport!, d.doubles)];
      if (d.hasMembers || canonical == null) {
        continue;
      }
      final (String from, TestDouble original) = canonical;
      if (from == path && original.line == d.line) {
        continue;
      }
      found.add(
        violation(
          path,
          d.line,
          '`${d.name}` redeclares `${original.name}` from $from; import it '
          'instead',
        ),
      );
    }
    return found;
  }
}
