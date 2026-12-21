import 'package:freezed_annotation/freezed_annotation.dart';

part 'result.freezed.dart';

@Freezed(
  fromJson: false,
  toJson: false,
  map: FreezedMapOptions.none,
  when: FreezedWhenOptions.none,
)
abstract class GateResult with _$GateResult {
  factory GateResult(
    String gate, {
    required bool ok,
    required String summary,
    Map<String, Object?>? data,
    Map<String, Object?>? details,
  }) => GateResult._of(
    gate,
    ok: ok,
    summary: summary,
    data: data ?? const <String, Object?>{},
    details: details ?? const <String, Object?>{},
  );
  const GateResult._();

  const factory GateResult._of(
    String gate, {
    required bool ok,
    required String summary,
    required Map<String, Object?> data,
    required Map<String, Object?> details,
  }) = _GateResult;

  Map<String, Object?> toJson({String? report}) => <String, Object?>{
    'gate': gate,
    'ok': ok,
    'summary': summary,
    'report': ?report,
    ...data,
  };
}

class GateError implements Exception {
  GateError(this.message, {this.transient = false});

  final String message;
  final bool transient;

  @override
  String toString() => message;
}
