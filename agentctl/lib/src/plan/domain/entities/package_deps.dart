import 'package:freezed_annotation/freezed_annotation.dart';

part 'package_deps.freezed.dart';

/// One package's `deps:`: the raw `add:`, `remove:` and `upgrade:` strings of
/// a step.
@freezed
abstract class PackageDeps with _$PackageDeps {
  const PackageDeps._();

  const factory PackageDeps({
    @Default([]) List<String> add,
    @Default([]) List<String> remove,
    @Default([]) List<String> upgrade,
  }) = _PackageDeps;

  bool get isEmpty => add.isEmpty && remove.isEmpty && upgrade.isEmpty;
}
