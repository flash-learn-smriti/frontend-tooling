import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

String writeReport(
  String root,
  String topic,
  String name,
  GateResult r, {
  required FileStore files,
}) {
  final String rel = p.posix.join('.agent', 'runs', topic, '$name.json');
  files
      .write(
        p.posix.join(root, rel),
        const JsonEncoder.withIndent('  ')
            .convert(<String, Object?>{...r.toJson(), 'details': r.details}),
      )
      .orThrow();
  return rel;
}
