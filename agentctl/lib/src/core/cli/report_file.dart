import 'dart:convert';

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:path/path.dart' as p;

/// Writes the full result to `.agent/runs/<topic>/<name>.json` and returns the
/// relative path.
String writeReport(
  String root,
  String topic,
  String name,
  GateResult r, {
  required FileStore files,
}) {
  final rel = p.posix.join('.agent', 'runs', topic, '$name.json');
  files
      .write(
        p.join(root, rel),
        const JsonEncoder.withIndent('  ')
            .convert({...r.toJson(), 'details': r.details}),
      )
      .orThrow();
  return rel;
}
