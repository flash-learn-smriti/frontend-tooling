import 'package:analyzer/dart/ast/ast.dart';

import 'package:ws_runner/src/lint/lint_rule.dart';
import 'package:ws_runner/src/lint/structure.dart';

final RegExp _domain = RegExp(
  r'^(apps|packages)/[^/]+/lib/src/(.+/)?domain/.+\.dart$',
);
const List<String> _banned = <String>[
  'package:flutter/',
  'dart:io',
  'dart:ui',
  'package:drift/',
  'package:dio/',
  'package:hive/',
  'package:hive_ce/',
];

/// `smriti/domain-pure`: a file under `lib/src/**/domain/` imports neither
/// Flutter, `dart:io`, `dart:ui` nor a data-layer package.
class DomainPureRule extends StructureRule {
  DomainPureRule()
    : super(
        id: 'smriti/domain-pure',
        guide: architectureLintGuide,
        covers: const <String>[
          'smriti/domain-pure',
          'dart:io',
          'package:drift/',
        ],
        needsUnit: true,
      );

  @override
  bool appliesTo(String path) => _domain.hasMatch(path);

  @override
  List<LintViolation> check(
    String path,
    String source, [
    CompilationUnit? unit,
  ]) => <LintViolation>[
    for (final UriDirective d in directivesOf(unit!))
      if (d.node is NamespaceDirective &&
          _banned.any(
            (String b) =>
                d.uri == b || (b.endsWith('/') && d.uri.startsWith(b)),
          ))
        violation(
          path,
          d.line,
          '`${d.uri}` in the domain layer; keep domain pure Dart and move '
          'the dependency to data/ or presentation/',
        ),
  ];
}
