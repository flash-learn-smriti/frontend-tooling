import 'package:agentctl/src/workspace/domain/workspace.dart';

List<List<String>> reviewBatches(Map<String, int> sizes, {required int limit}) {
  final Map<String, List<String>> byPackage = <String, List<String>>{};
  for (final String f in sizes.keys) {
    byPackage
        .putIfAbsent(Workspace.owningPackage(f) ?? '', () => <String>[])
        .add(f);
  }
  final List<List<String>> batches = <List<String>>[];
  List<String> current = <String>[];
  int size = 0;
  void add(List<String> files, int n) {
    if (current.isNotEmpty && size + n > limit) {
      batches.add(current);
      current = <String>[];
      size = 0;
    }
    current.addAll(files);
    size += n;
  }

  for (final String package in byPackage.keys.toList()..sort()) {
    final List<String> files = byPackage[package]!..sort();
    final int total = files.fold(0, (int n, String f) => n + sizes[f]!);
    if (total <= limit) {
      add(files, total);
    } else {
      for (final String f in files) {
        add(<String>[f], sizes[f]!);
      }
    }
  }
  if (current.isNotEmpty) {
    batches.add(current);
  }
  return batches;
}

(List<String>, List<String>) halves(List<String> files) {
  final int at = (files.length + 1) ~/ 2;
  return (files.sublist(0, at), files.sublist(at));
}
