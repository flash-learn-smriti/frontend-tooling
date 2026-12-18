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
  Map<String, String> _sources = const <String, String>{};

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
    _sources = sources;
  }

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) {
    if (!_sources.containsKey(path)) {
      return const <LintViolation>[];
    }
    final String name = p.posix.basename(path);
    final List<String>? need = _siblings[name];
    final String dir = p.posix.dirname(path);
    final List<LintViolation> out = <LintViolation>[];
    if (need != null) {
      final List<String> missing = <String>[
        for (final String s in need)
          if (!_sources.containsKey('$dir/$s')) s,
      ];
      if (missing.isNotEmpty) {
        out.add(
          violation(
            path,
            1,
            '${p.posix.basename(dir)}/ needs ${missing.map((String m) => '`$m`').join(', ')} beside `$name`',
          ),
        );
      }
    }
    if (name == 'inputs.dart') {
      final String? states = _sources['$dir/states.dart'];
      if (states == null || !states.contains('FormzMixin')) {
        out.add(
          violation(
            path,
            1,
            '`inputs.dart` only sits beside a form bloc: a `states.dart` '
            'whose state mixes in `FormzMixin`',
          ),
        );
      }
    }
    return out;
  }
}
