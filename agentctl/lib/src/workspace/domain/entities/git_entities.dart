import 'package:freezed_annotation/freezed_annotation.dart';

part 'git_entities.freezed.dart';

bool isGateIgnored(String path) =>
    path.startsWith('.agent/') || RegExp('(^|/)coverage/').hasMatch(path);

enum MergeOutcome { upToDate, merged, conflict }

@freezed
abstract class Change with _$Change {
  const factory Change(String status, String path) = _Change;
  const Change._();

  bool get isTest =>
      path.contains('/test/') ||
      path.contains('/integration_test/') ||
      path.startsWith('test/') ||
      path.startsWith('integration_test/');
  bool get isDart => path.endsWith('.dart');

  @override
  String toString() => '$status $path';
}
