import 'dart:async';
import 'dart:math';

import 'package:test/test.dart';

const int kSeededSeed = 20260930;
const int kSeededRuns = 100;

void seededProperty<T>(
  String description,
  T Function(Random random) generate,
  FutureOr<void> Function(T value) body, {
  int runs = kSeededRuns,
  int seed = kSeededSeed,
}) {
  test(description, () async {
    final Random random = Random(seed);
    for (int i = 0; i < runs; i++) {
      await body(generate(random));
    }
  });
}

int intIn(Random random, int min, int max) =>
    min + random.nextInt(max - min + 1);

List<int> intListIn(Random random, int min, int max, {int maxLength = 10}) =>
    <int>[
      for (int i = random.nextInt(maxLength + 1); i > 0; i--)
        intIn(random, min, max),
    ];
