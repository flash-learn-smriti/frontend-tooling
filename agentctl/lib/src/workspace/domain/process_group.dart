import 'dart:io';

/// A command line that starts [executable] as the leader of its own process
/// group, so that killing the group reaches every descendant.
class GroupedCommand {
  const GroupedCommand(this.executable, this.args, {required this.grouped});

  final String executable;
  final List<String> args;
  final bool grouped;
}

const String _perlLeader = r'setpgrp(0,0); exec {$ARGV[0]} @ARGV; exit 127;';

/// Wraps [executable] and [args] so the child leads a new process group:
/// `setsid --wait` on Linux, a `/usr/bin/perl` exec on macOS (which ships no
/// `setsid`). Perl `exec`s, so the child keeps the wrapper's pid and exit code.
/// Other platforms run the command unchanged.
GroupedCommand groupedCommand(
  String executable,
  List<String> args, {
  bool? linux,
  bool? macos,
}) {
  if (linux ?? Platform.isLinux) {
    return GroupedCommand('setsid', <String>[
      '--wait',
      executable,
      ...args,
    ], grouped: true);
  }
  if (macos ?? Platform.isMacOS) {
    return GroupedCommand('/usr/bin/perl', <String>[
      '-e',
      _perlLeader,
      executable,
      ...args,
    ], grouped: true);
  }
  return GroupedCommand(executable, args, grouped: false);
}
