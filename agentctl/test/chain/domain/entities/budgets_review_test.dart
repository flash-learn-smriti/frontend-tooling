import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

Object? _budgets(String yaml) => (loadYaml(yaml) as YamlMap)['budgets'];

void main() {
  test('review_tokens is read from the budgets map and is separate from '
      'phase_tokens (F3)', () {
    final Budgets b = parseBudgets(
      _budgets('budgets:\n  phase_tokens: 1000\n  review_tokens: 7000\n'),
    ).orThrow();
    expect(b.phaseTokens, 1000);
    expect(b.reviewTokens, 7000);
    expect(const Budgets(reviewTokens: 9).reviewTokens, 9);
  });

  test('an absent review_tokens is the Budgets default, a positive number '
      '(F3)', () {
    expect(
      parseBudgets(_budgets('budgets:\n  run_tokens: 5\n'))
          .orThrow()
          .reviewTokens,
      const Budgets().reviewTokens,
    );
    expect(const Budgets().reviewTokens, greaterThan(0));
  });

  test('a non-positive review_tokens fails naming the key (F3)', () {
    for (final String bad in <String>['0', '-1', 'lots']) {
      final Either<Failure, Budgets> r = parseBudgets(
        _budgets('budgets:\n  review_tokens: $bad\n'),
      );
      expect(
        r.match((Failure f) => f.message, (_) => null),
        'tool/agentctl/config.yaml: budgets.review_tokens must be a '
        'positive int',
        reason: bad,
      );
    }
  });

  test('config.yaml sets review_tokens explicitly (F3)', () {
    final Object? node = (loadYaml(
      File('config.yaml').readAsStringSync(),
    ) as YamlMap)['budgets'];
    expect((node! as YamlMap)['review_tokens'], isNotNull);
    expect(
      parseBudgets(node).orThrow().reviewTokens,
      (node as YamlMap)['review_tokens'],
    );
  });
}
