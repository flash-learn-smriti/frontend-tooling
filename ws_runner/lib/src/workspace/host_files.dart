import 'dart:io';

/// Opens files and directories, so callers can put another file system behind it.
abstract interface class HostFiles {
  File file(String path);

  Directory directory(String path);
}
