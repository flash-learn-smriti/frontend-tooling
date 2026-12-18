import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/file_shape.dart';
import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

final RegExp _packageBarrel = RegExp(
  r'^(apps|packages)/[^/]+/lib/[^/]+\.dart$',
);
const Set<String> _fixedNames = <String>{
  'bloc.dart',
  'cubit.dart',
  'events.dart',
  'states.dart',
  'inputs.dart',
  'barrel.dart',
  'configure_dependencies.dart',
};

/// `smriti/file-class-match`: a file under an app's or a package's `lib/` is
/// named after its first public class, mixin, enum or extension type in
/// snake_case (`deck_page.dart` declares `DeckPage`). Exempt: `part` files,
/// package barrels (`lib/*.dart`) and the fixed names (`bloc.dart`,
/// `cubit.dart`, `events.dart`, `states.dart`, `inputs.dart`, `barrel.dart`,
/// `configure_dependencies.dart`). The words may come in another order
/// (`export_file_system_io.dart` declares `IoExportFileSystem`), and a file
/// under `interactions/` is named after its intent's stem
/// (`go_back.dart` declares `GoBackIntent` and `GoBackAction`).
class FileClassMatchRule extends StructureRule {
  @override
  String get id => 'smriti/file-class-match';

  @override
  String get guide => namingLintGuide;

  @override
  List<String> get covers => const <String>[
    'smriti/file-class-match',
    'name the file after its public type',
  ];

  @override
  bool get needsUnit => true;

  @override
  bool appliesTo(String path) =>
      isAppLibSource(path) &&
      !_packageBarrel.hasMatch(path) &&
      !_fixedNames.contains(p.posix.basename(path));

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (isPartFile(unit!)) {
      return const <LintViolation>[];
    }
    final List<CompilationUnitMember> public = <CompilationUnitMember>[
      for (final CompilationUnitMember d in unit.declarations)
        if (typeNameOf(d) case final String name when isPublicName(name)) d,
    ];
    if (public.isEmpty) {
      return const <LintViolation>[];
    }
    final List<String> base = _words(p.posix.basenameWithoutExtension(path));
    final bool interaction = _interactions.hasMatch(path);
    for (final CompilationUnitMember d in public) {
      final String name = typeNameOf(d)!;
      if (_sameWords(base, _words(snakeCase(name))) ||
          (interaction &&
              _sameWords(
                base,
                _words(snakeCase(name.replaceFirst(_pairSuffix, ''))),
              ))) {
        return const <LintViolation>[];
      }
    }
    final String first = typeNameOf(public.first)!;
    return <LintViolation>[
      at(
        path,
        unit,
        public.first,
        'name the file after its public type: rename it to '
        '${snakeCase(first)}.dart, or rename $first',
      ),
    ];
  }
}

final RegExp _interactions = RegExp(r'/interactions/[^/]+\.dart$');
final RegExp _pairSuffix = RegExp(r'(Intent|Action)$');

List<String> _words(String snake) =>
    snake.split('_').where((String w) => w.isNotEmpty).toList()..sort();

bool _sameWords(List<String> a, List<String> b) =>
    a.length == b.length &&
    <int>[for (int i = 0; i < a.length; i++) i].every((int i) => a[i] == b[i]);
