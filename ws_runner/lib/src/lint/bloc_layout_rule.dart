import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/ui_rule.dart';

const Map<String, List<String>> _siblings = <String, List<String>>{
  'bloc.dart': <String>['barrel.dart', 'events.dart', 'states.dart'],
  'cubit.dart': <String>['barrel.dart', 'states.dart'],
};

/// `smriti/bloc-layout`: a directory holding `bloc.dart` also holds
/// `barrel.dart`, `events.dart` and `states.dart`; one holding `cubit.dart`
/// holds `barrel.dart` and `states.dart`. `inputs.dart` sits only beside a
/// form bloc's `states.dart`, one that mixes in `FormzMixin`.
class BlocLayoutRule extends LintRule {
  Map<String, List<LintViolation>> _byPath =
      const <String, List<LintViolation>>{};

  @override
  String get id => 'smriti/bloc-layout';

  @override
  String get guide => 'docs/guides/state_management.md#Bloc directory layout';
  @override
  List<String> get covers => const <String>[
    'smriti/bloc-layout',
    'inputs.dart',
    'FormzMixin',
  ];

  @override
  bool get crossFile => true;

  @override
  bool appliesTo(String path) => isAppLibSource(path);

  @override
  void prepare(Map<String, String> sources) {
    _byPath = <String, List<LintViolation>>{};
    void add(String path, String message) =>
        (_byPath[path] ??= <LintViolation>[]).add(violation(path, 1, message));

    for (final String path in sources.keys) {
      final String dir = p.posix.dirname(path);
      final String name = p.posix.basename(path);
      final List<String>? need = _siblings[name];
      if (need != null) {
        final List<String> missing = <String>[
          for (final String s in need)
            if (!sources.containsKey('$dir/$s')) s,
        ];
        if (missing.isNotEmpty) {
          add(
            path,
            '${p.posix.basename(dir)}/ needs ${missing.map((String m) => '`$m`').join(', ')} beside `$name`',
          );
        }
      }
      if (name == 'inputs.dart') {
        final String? states = sources['$dir/states.dart'];
        if (states == null || !states.contains('FormzMixin')) {
          add(
            path,
            '`inputs.dart` only sits beside a form bloc: a `states.dart` '
            'whose state mixes in `FormzMixin`',
          );
        }
      }
    }
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => _byPath[path] ?? const <LintViolation>[];
}
