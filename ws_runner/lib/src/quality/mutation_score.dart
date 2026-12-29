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
    final int? percent = _mutationPercent(raw[path]);
    if (percent == null) {
      unavailable = true;
    } else if (percent < 80) {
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

int? _mutationPercent(Object? entry) {
  if (entry is! Map<Object?, Object?>) {
    return null;
  }
  final Object? killedValue = entry['killed'];
  final Object? survivedValue = entry['survived'];
  if (killedValue is! int ||
      survivedValue is! int ||
      killedValue < 0 ||
      survivedValue < 0) {
    return null;
  }
  if (!_hasValidOptionalMutationCounts(
    entry,
    entry['equivalent'],
    entry['invalid'],
  )) {
    return null;
  }
  final int eligible = killedValue + survivedValue;
  if (eligible == 0) {
    return null;
  }
  return (killedValue * 100 / eligible).floor();
}
