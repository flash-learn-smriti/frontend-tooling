import 'package:freezed_annotation/freezed_annotation.dart';

part 'result.freezed.dart';

/// A gate's verdict. [data] is printed (keep it small — an agent relays it);
/// [details] only goes to the report file an agent can read on demand.
@Freezed(
  fromJson: false,
  toJson: false,
  map: FreezedMapOptions.none,
  when: FreezedWhenOptions.none,
)
abstract class GateResult with _$GateResult {
  const GateResult._();

  const factory GateResult._of(
    String gate, {
    required bool ok,
    required String summary,
    required Map<String, Object?> data,
    required Map<String, Object?> details,
  }) = _GateResult;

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
    data: data ?? const {},
    details: details ?? const {},
  );

  Map<String, Object?> toJson({String? report}) => {
    'gate': gate,
    'ok': ok,
    'summary': summary,
    'report': ?report,
    ...data,
  };
}

/// Raised for bad usage or an environment the gate can't run in (exit 2).
class GateError implements Exception {
  /// [transient]: the failure looks like a network or GitHub outage, so the
  /// same call may succeed later. Only the code that saw the raw output knows.
  GateError(this.message, {this.transient = false});

  final String message;
  final bool transient;

  @override
  String toString() => message;
}
