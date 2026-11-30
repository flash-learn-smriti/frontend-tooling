import 'package:freezed_annotation/freezed_annotation.dart';

part 'git_entities.freezed.dart';

/// Paths ignored by every cleanliness check: gate reports and coverage output.
bool isGateIgnored(String path) =>
    path.startsWith('.agent/') || RegExp(r'(^|/)coverage/').hasMatch(path);

enum MergeOutcome { upToDate, merged, conflict }

/// A working-tree change relative to some revision.
@freezed
abstract class Change with _$Change {
  const Change._();

  /// [status] is `A`, `M` or `D`.
  const factory Change(String status, String path) = _Change;

  bool get isTest =>
      path.contains('/test/') ||
      path.contains('/integration_test/') ||
      path.startsWith('test/') ||
      path.startsWith('integration_test/');
  bool get isDart => path.endsWith('.dart');

  @override
  String toString() => '$status $path';
}
