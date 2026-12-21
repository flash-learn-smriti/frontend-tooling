import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

/// `smriti/stray-gitkeep`: a `.gitkeep` only in a directory with no other
/// file.
///
/// ponytail: sees the files `ws lint` reads (Dart, ARB and structure files),
/// so a `.gitkeep` beside only an image or a JSON fixture goes unreported.
class StrayGitkeepRule extends LintRule {
  Set<String> _filled = const <String>{};

  @override
  String get id => 'smriti/stray-gitkeep';

  @override
  String get guide => architectureLintGuide;

  @override
  List<String> get covers => const <String>['smriti/stray-gitkeep', '.gitkeep'];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => true;

  @override
  bool reportsOn(String path) => p.posix.basename(path) == '.gitkeep';

  @override
  void prepare(Map<String, String> sources) {
    _filled = <String>{
      for (final String path in sources.keys)
        if (p.posix.basename(path) != '.gitkeep') p.posix.dirname(path),
    };
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) =>
      p.posix.basename(path) == '.gitkeep' &&
          _filled.contains(p.posix.dirname(path))
      ? <LintViolation>[
          violation(
            path,
            1,
            'the directory holds files; delete the `.gitkeep`',
          ),
        ]
      : const <LintViolation>[];
}
