---
tags: [run-failure]
topic: agentctl_filesys
chain: "01"
finished: 2026-10-13
kind: gate
where: "01-07"
gate: "green"
failures: 2
cause: "verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/state_file_test.dart test/gates/data/run_sh_launcher_test.dart test/motion_check_test.dart test/workspace/data/repositories/git_repository_remote_test.dart"
---
# green failed at 01-07 in chain 01

[[specs/agentctl_filesys/runs/chain-01|Chain 01 run]]
