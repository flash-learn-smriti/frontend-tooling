import 'package:ws_runner/src/quality/context.dart';

bool _hasValidOptionalMutationCounts(
  Map<Object?, Object?> entry,
  Object? equivalentValue,
  Object? invalidValue,
) =>
    (!entry.containsKey('equivalent') ||
        (equivalentValue is int && equivalentValue >= 0)) &&
    (!entry.containsKey('invalid') ||
        (invalidValue is int && invalidValue >= 0));

void checkMutationScore(QualityContext context) {
  final Object? raw = context.evidence['mutations'];
  if (raw is! Map<Object?, Object?>) {
    context.unavailable('mutation-score', 'mutation evidence is missing');
    return;
  }

  bool unavailable = false;
  for (final String path in context.targets) {
    final Object? entry = raw[path];
    if (entry is! Map<Object?, Object?>) {
      unavailable = true;
      continue;
    }
    final Object? killedValue = entry['killed'];
    final Object? survivedValue = entry['survived'];
    final Object? equivalentValue = entry['equivalent'];
    final Object? invalidValue = entry['invalid'];
    if (killedValue is! int ||
        survivedValue is! int ||
        killedValue < 0 ||
        survivedValue < 0) {
      unavailable = true;
      continue;
    }
    if (!_hasValidOptionalMutationCounts(
      entry,
      equivalentValue,
      invalidValue,
    )) {
      unavailable = true;
      continue;
    }
    final int eligible = killedValue + survivedValue;
    if (eligible == 0) {
      unavailable = true;
      continue;
    }
    final int percent = (killedValue * 100 / eligible).floor();
    if (percent < 80) {
      context.report(
        'mutation-score',
        path,
        0,
        'mutation score for $path is $percent% (below 80%)',
      );
    }
  }
  if (unavailable) {
    context.unavailable(
      'mutation-score',
      'mutation evidence is incomplete or has no eligible mutants',
    );
  }
}
