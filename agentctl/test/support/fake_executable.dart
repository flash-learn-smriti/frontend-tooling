import 'dart:io';

import 'package:path/path.dart' as p;

String fakeExecutable(
  String dir,
  String name, {
  required String sh,
  required String cmd,
}) {
  if (Platform.isWindows) {
    final String batch = p.join(dir, '$name.bat');
    File(batch).writeAsStringSync('@echo off\r\n$cmd\r\n');
    return batch;
  }
  final String path = p.join(dir, name);
  File(path).writeAsStringSync('#!/usr/bin/env zsh\n$sh\n');
  Process.runSync('chmod', <String>['0755', path]);
  return path;
}
