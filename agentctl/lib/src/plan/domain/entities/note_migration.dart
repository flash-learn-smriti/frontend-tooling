import 'package:freezed_annotation/freezed_annotation.dart';

part 'note_migration.freezed.dart';

/// What migrating one spec would write, computed before anything is written.
@freezed
abstract class NoteMigration with _$NoteMigration {
  const factory NoteMigration({
    required Map<String, String> writes,
    required List<String> conflicts,
  }) = _NoteMigration;
}
