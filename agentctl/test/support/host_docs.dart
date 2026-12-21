import 'dart:io';

File? hostDoc(String path) {
  final String? root = Platform.environment['WS_ROOT'];
  if (root == null || root.isEmpty) {
    return null;
  }
  final File file = File('$root/$path');
  return file.existsSync() ? file : null;
}

String hostDocText(String path) => hostDoc(path)?.readAsStringSync() ?? '';
