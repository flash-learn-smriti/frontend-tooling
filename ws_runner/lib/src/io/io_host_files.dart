import 'dart:io';

import 'package:ws_runner/src/workspace/host_files.dart';

/// [HostFiles] on the real file system.
class IoHostFiles implements HostFiles {
  const IoHostFiles();

  @override
  File file(String path) => File(path);

  @override
  Directory directory(String path) => Directory(path);
}
