import 'package:agentctl/src/workspace/domain/workspace.dart';

/// [sizes] (file → diff characters) in review batches of at most [limit]
/// characters: files grouped by package, a package kept whole when it fits
/// the current batch, split by file when it is larger than a batch.
List<List<String>> reviewBatches(Map<String, int> sizes, {required int limit}) {
  final byPackage = <String, List<String>>{};
  for (final f in sizes.keys) {
    byPackage.putIfAbsent(Workspace.owningPackage(f) ?? '', () => []).add(f);
  }
  final batches = <List<String>>[];
  var current = <String>[];
  var size = 0;
  void add(List<String> files, int n) {
    if (current.isNotEmpty && size + n > limit) {
      batches.add(current);
      current = [];
      size = 0;
    }
    current.addAll(files);
    size += n;
  }

  for (final package in byPackage.keys.toList()..sort()) {
    final files = byPackage[package]!..sort();
    final total = files.fold(0, (n, f) => n + sizes[f]!);
    if (total <= limit) {
      add(files, total);
    } else {
      for (final f in files) {
        add([f], sizes[f]!);
      }
    }
  }
  if (current.isNotEmpty) batches.add(current);
  return batches;
}

/// [files] in two halves, in order, the first taking the odd one out.
(List<String>, List<String>) halves(List<String> files) {
  final at = (files.length + 1) ~/ 2;
  return (files.sublist(0, at), files.sublist(at));
}
