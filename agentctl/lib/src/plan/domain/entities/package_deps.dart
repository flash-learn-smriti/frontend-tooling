import 'package:freezed_annotation/freezed_annotation.dart';

part 'package_deps.freezed.dart';

@freezed
abstract class PackageDeps with _$PackageDeps {
  const factory PackageDeps({
    @Default(<String>[]) List<String> add,
    @Default(<String>[]) List<String> remove,
    @Default(<String>[]) List<String> upgrade,
  }) = _PackageDeps;
  const PackageDeps._();

  bool get isEmpty => add.isEmpty && remove.isEmpty && upgrade.isEmpty;
}
