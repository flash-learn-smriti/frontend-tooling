import 'dart:io';

String? posixOnly(String reason) => Platform.isWindows ? reason : null;
