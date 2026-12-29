import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/test_rule.dart';

final RegExp _flutterMember = RegExp('^(apps|packages)/');

/// `smriti/fallback-values`: `registerFallbackValue` is called only from a
/// `flutter_test_config.dart`, once per suite.
class FallbackValuesRule extends TestLintRule {
  const FallbackValuesRule()
    : super(
        id: 'smriti/fallback-values',
        covers: const <String>[
          'smriti/fallback-values',
          'registerFallbackValue',
        ],
      );

  @override
  bool appliesTo(String path) =>
      super.appliesTo(path) &&
      _flutterMember.hasMatch(path) &&
      p.posix.basename(path) != 'flutter_test_config.dart';

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!source.contains('registerFallbackValue')) {
      return const <LintViolation>[];
    }
    return <LintViolation>[
      for (final MethodInvocation m in topLevelCalls(unit!, const <String>{
        'registerFallbackValue',
      }))
        at(
          path,
          unit,
          m,
          'registerFallbackValue outside flutter_test_config.dart; move it to '
          "the package's test/flutter_test_config.dart testExecutable",
        ),
    ];
  }
}
