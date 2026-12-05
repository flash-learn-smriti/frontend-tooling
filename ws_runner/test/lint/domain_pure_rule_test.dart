import 'package:test/test.dart';
import 'package:ws_runner/ws_runner.dart';

import 'support/run_rule.dart';

void main() {
  const String path = 'packages/feature_a/lib/src/domain/entities/a.dart';

  test('applies to domain files only', () {
    final DomainPureRule r = DomainPureRule();
    expect(r.appliesTo(path), isTrue);
    expect(r.appliesTo('packages/a/lib/src/auth/domain/x.dart'), isTrue);
    expect(r.appliesTo('packages/a/lib/src/data/x.dart'), isFalse);
  });

  test('flags Flutter, dart:io, dart:ui and data-layer imports', () {
    expect(
      violationLines(
        DomainPureRule(),
        "import 'package:flutter/foundation.dart';\n"
        "import 'dart:io';\n"
        "import 'dart:ui';\n"
        "import 'package:drift/drift.dart';\n"
        "export 'package:dio/dio.dart';\n",
        path: path,
      ),
      <int>[1, 2, 3, 4, 5],
    );
  });

  test('passes pure Dart imports', () {
    expect(
      violationLines(
        DomainPureRule(),
        "import 'dart:async';\n"
        "import 'package:meta/meta.dart';\n"
        "import 'package:fpdart/fpdart.dart';\n",
        path: path,
      ),
      isEmpty,
    );
  });
}
