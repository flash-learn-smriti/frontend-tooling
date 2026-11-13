---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A11
---
# A11 · Given SandboxLauncher.run('flutter'

Given `SandboxLauncher.run(['flutter', '--version'], …)`, when it runs, then it calls `bash <run.sh> flutter --version` with the given cwd, env and timeout and returns the process result as today's call sites read it (exit code as data, 124 on timeout).
