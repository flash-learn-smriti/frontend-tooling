# The agent workflow's recipes, shared by every agentctl host. frontend-tooling owns this file; a host
# imports it, through a symlink when it is another repository. The host's justfile defines AGENTCTL,
# TRUSTED, MAIN_CHECKOUT (its main checkout, relative to the justfile), FEATURE_START_FLAGS and the
# argument defaults (NAME, TOPIC, ...).

# ── agent workflow: specs and plans ─────────────────────────────────────────

# scaffold docs/specs/<name>/requirements.md from the template, on a feature branch only
# (feature-start already does this; refuses main and dev)
#   just spec NAME=<snake_case> [ISSUE=<n>]   (or: just spec <name> [<issue>])
[unix]
[positional-arguments]
[group('workflow')]
spec *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    name={{quote(NAME)}}; issue={{quote(ISSUE)}}
    args_parse 'usage: just spec NAME=<snake_case> [ISSUE=<n>]' 'NAME! ISSUE' '' "$@"
    {{AGENTCTL}} new-spec "$name" $issue

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
spec *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just spec NAME=<snake_case> [ISSUE=<n>]' -Positional @('NAME!','ISSUE') -Named @() -Defaults @{ NAME = '{{replace_regex(NAME, "(['‘’‚‛])", "${1}${1}")}}'; ISSUE = '{{replace_regex(ISSUE, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $name = $p.NAME
    $issue = $p.ISSUE
    $issueArg = @(); if ($issue) { $issueArg = @($issue) }
    $PSNativeCommandUseErrorActionPreference = $false
    {{AGENTCTL}} new-spec $name @issueArg
    exit $LASTEXITCODE

# validate a plan's plan.md and step frontmatter   just plan-check TOPIC=<name>
[unix]
[positional-arguments]
[group('workflow')]
plan-check *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just plan-check TOPIC=<name>' 'TOPIC!' '' "$@"
    {{AGENTCTL}} plan-check "$topic"

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
plan-check *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just plan-check TOPIC=<name>' -Positional @('TOPIC!') -Named @() -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $PSNativeCommandUseErrorActionPreference = $false
    {{AGENTCTL}} plan-check $topic
    exit $LASTEXITCODE

# convert a finished old-format spec to notes   just migrate-notes TOPIC=<name> [FORCE=1]
[unix]
[positional-arguments]
[group('workflow')]
migrate-notes *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}; force={{quote(FORCE)}}
    args_parse 'usage: just migrate-notes TOPIC=<name> [FORCE=1]' 'TOPIC!' 'FORCE' "$@"
    {{AGENTCTL}} migrate-notes "$topic" ${force:+--force} | jq -r '
      (.summary // .error // empty),
      ((.changed // [])[] | "  " + .),
      ((.issues // [])[] | "  ! " + .)'

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
migrate-notes *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just migrate-notes TOPIC=<name> [FORCE=1]' -Positional @('TOPIC!') -Named @('FORCE') -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}'; FORCE = '{{replace_regex(FORCE, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $force = $p.FORCE
    $forceArg = @(); if ($force) { $forceArg = @('--force') }
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    $filter = @(
        '(.summary // .error // empty),',
        '((.changed // [])[] | "  " + .),',
        '((.issues // [])[] | "  ! " + .)'
    ) -join "`n"
    $filterFile = Join-Path ([IO.Path]::GetTempPath()) ("migrate-notes-" + [guid]::NewGuid().ToString('N') + '.jq')
    [IO.File]::WriteAllText($filterFile, $filter, [Text.UTF8Encoding]::new($false))
    try {
        $PSNativeCommandUseErrorActionPreference = $false
        $out = {{AGENTCTL}} migrate-notes $topic @forceArg
        $rc = $LASTEXITCODE
        $out | jq -r -f $filterFile
        $jrc = $LASTEXITCODE
    } finally { Remove-Item -Force -ErrorAction SilentlyContinue $filterFile }
    if ($jrc -ne 0) { exit $jrc }
    exit $rc

# refresh the Progress block + Status of a spec's requirements.md   just progress TOPIC=<name>
[unix]
[positional-arguments]
[group('workflow')]
progress *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just progress TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" progress "$topic"

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
progress *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just progress TOPIC=<name>' -Positional @('TOPIC!') -Named @() -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $PSNativeCommandUseErrorActionPreference = $false
    {{TRUSTED}} $topic progress $topic
    exit $LASTEXITCODE

# ── agent workflow: feature lifecycle (frontend-tooling repo, docs/workflow/agentic_workflow.md) ─────────────────
# Arguments go as KEY=value (or positionally in the order shown).

# commit docs/milestones/<slug>.md to dev, then create the GitHub milestone, feature issues,
# dependencies and board cards (safe to re-run)
#   just publish-milestone SLUG=<slug>   (run from the main checkout, on dev)
[unix]
[positional-arguments]
[group('workflow')]
publish-milestone *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    slug={{quote(SLUG)}}
    args_parse 'usage: just publish-milestone SLUG=<slug>' 'SLUG!' '' "$@"
    {{AGENTCTL}} publish-milestone "$slug"

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
publish-milestone *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just publish-milestone SLUG=<slug>' -Positional @('SLUG!') -Named @() -Defaults @{ SLUG = '{{replace_regex(SLUG, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $slug = $p.SLUG
    $PSNativeCommandUseErrorActionPreference = $false
    {{AGENTCTL}} publish-milestone $slug
    exit $LASTEXITCODE

# worktree ../<repo>-wk-<topic> on feat-<topic> from origin/dev, spec committed on it,
# the host's untracked inputs copied in (secrets come from the vault, not copied files), pub get, codegen
#   just feature-start TOPIC=<name> [ISSUE=<n>] [FORCE=1]   (run from the main checkout)
#   FORCE=1 starts although a feature the issue depends on is still open
[unix]
[positional-arguments]
[group('workflow')]
feature-start *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}; issue={{quote(ISSUE)}}; force={{quote(FORCE)}}
    args_parse 'usage: just feature-start TOPIC=<name> [ISSUE=<n>] [FORCE=1]' 'TOPIC! ISSUE' 'FORCE' "$@"
    {{AGENTCTL}} feature-start "$topic" $issue {{FEATURE_START_FLAGS}} ${force:+--force}

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
feature-start *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just feature-start TOPIC=<name> [ISSUE=<n>] [FORCE=1]' -Positional @('TOPIC!','ISSUE') -Named @('FORCE') -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}'; ISSUE = '{{replace_regex(ISSUE, "(['‘’‚‛])", "${1}${1}")}}'; FORCE = '{{replace_regex(FORCE, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $issue = $p.ISSUE
    $force = $p.FORCE
    $issueArg = @(); if ($issue) { $issueArg = @($issue) }
    $forceArg = @(); if ($force) { $forceArg = @('--force') }
    $PSNativeCommandUseErrorActionPreference = $false
    {{AGENTCTL}} feature-start $topic @issueArg {{FEATURE_START_FLAGS}} @forceArg
    exit $LASTEXITCODE

# commit the plan, create chain sub-issues and labels, open the draft feature PR into dev
#   just publish-plan TOPIC=<name>   (in the feature worktree)
[unix]
[positional-arguments]
[group('workflow')]
publish-plan *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just publish-plan TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" publish-plan "$topic"

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
publish-plan *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just publish-plan TOPIC=<name>' -Positional @('TOPIC!') -Named @() -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $PSNativeCommandUseErrorActionPreference = $false
    {{TRUSTED}} $topic publish-plan $topic
    exit $LASTEXITCODE

# run one task chain autonomously; re-run the same command to resume
# a halted chain re-run with nothing changed stops at once; RETRY=1 runs it again anyway
# the gate is wrong and the work is right: replaces the halted unit's gate verdict once, recorded in a
# commit trailer and the PR (never the chain gate or a snap); the variables go before the recipe
#   just chain TOPIC=<name> N=<NN> [RETRY=1]   (in the feature worktree)
#   just OVERRIDE=<CC-SS>/<red|green|polish|check> REASON="<text>" chain TOPIC=<name> N=<NN>
[unix]
[positional-arguments]
[group('workflow')]
chain *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}; n={{quote(N)}}; retry={{quote(RETRY)}}
    for a in "$@"; do
      case "$a" in OVERRIDE=*|REASON=*) echo "put OVERRIDE and REASON before the recipe: just OVERRIDE=<unit> REASON=\"<text>\" chain ..." >&2; exit 2 ;; esac
    done
    override={{quote(OVERRIDE)}}; reason={{quote(REASON)}}
    args_parse 'usage: just chain TOPIC=<name> N=<NN> [RETRY=1] [OVERRIDE=<unit> REASON=<text>]' 'TOPIC! N!' 'RETRY' "$@"
    [[ -z "$override" || -n "$reason" ]] || { echo "OVERRIDE needs REASON=\"<text>\"" >&2; exit 2; }
    # 75: the preflight restack changed agentctl itself (or dev moved the trusted root); start the new code once
    # 3: infrastructure (network, GitHub, an orchestrator error); nothing to fix, run once more
    # both re-runs go through the launcher
    # an override is spent by the first run only: the second never repeats it
    first=(); [[ -n "$override" ]] && first=(--override="$override" --reason="$reason")
    rc=0; {{TRUSTED}} "$topic" run-chain "$topic" "$n" ${retry:+--retry} ${first[@]+"${first[@]}"} || rc=$?
    [[ $rc -eq 75 || $rc -eq 3 ]] && { rc=0; {{TRUSTED}} "$topic" run-chain "$topic" "$n" ${retry:+--retry} || rc=$?; }
    exit $rc

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
chain *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    foreach ($a in $args) {
        if ($a -cmatch '^(OVERRIDE|REASON)=') { [Console]::Error.WriteLine('put OVERRIDE and REASON before the recipe: just OVERRIDE=<unit> REASON="<text>" chain ...'); exit 2 }
    }
    $override = '{{replace_regex(OVERRIDE, "(['‘’‚‛])", "${1}${1}")}}'; $reason = '{{replace_regex(REASON, "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just chain TOPIC=<name> N=<NN> [RETRY=1] [OVERRIDE=<unit> REASON=<text>]' -Positional @('TOPIC!','N!') -Named @('RETRY') -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}'; N = '{{replace_regex(N, "(['‘’‚‛])", "${1}${1}")}}'; RETRY = '{{replace_regex(RETRY, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $n = $p.N
    $retry = $p.RETRY
    if ($override -and -not $reason) { [Console]::Error.WriteLine('OVERRIDE needs REASON="<text>"'); exit 2 }
    $retryArg = @(); if ($retry) { $retryArg = @('--retry') }
    $first = @(); if ($override) { $first = @("--override=$override", "--reason=$reason") }
    $PSNativeCommandUseErrorActionPreference = $false
    $global:LASTEXITCODE = 0
    {{TRUSTED}} $topic run-chain $topic $n @retryArg @first
    $rc = $LASTEXITCODE
    if ($rc -eq 75 -or $rc -eq 3) {
        $global:LASTEXITCODE = 0
        {{TRUSTED}} $topic run-chain $topic $n @retryArg
        $rc = $LASTEXITCODE
    }
    exit $rc

# what a chain run is doing: agent, gate, sleeping (until when), or DEAD; exit 1 when DEAD
#   just status TOPIC=<name>
[unix]
[positional-arguments]
[group('workflow')]
status *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just status TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" status "$topic"

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
status *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just status TOPIC=<name>' -Positional @('TOPIC!') -Named @() -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $PSNativeCommandUseErrorActionPreference = $false
    {{TRUSTED}} $topic status $topic
    exit $LASTEXITCODE

# run every chain that isn't ready or merged, in order, stopping at the first failure
# RETRY=1 runs a halted chain again although nothing changed since its halt
#   just feature-run TOPIC=<name> [RETRY=1]   (in the feature worktree; re-run to resume)
[unix]
[positional-arguments]
[group('workflow')]
feature-run *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}; retry={{quote(RETRY)}}
    args_parse 'usage: just feature-run TOPIC=<name> [RETRY=1]' 'TOPIC!' 'RETRY' "$@"
    # 75: a restack changed agentctl itself; start the new code, at most 10 times
    rc=0
    for _ in $(seq 10); do
      rc=0; {{TRUSTED}} "$topic" feature-run "$topic" ${retry:+--retry} || rc=$?
      [[ $rc -eq 75 ]] || break
    done
    exit $rc

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
feature-run *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just feature-run TOPIC=<name> [RETRY=1]' -Positional @('TOPIC!') -Named @('RETRY') -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}'; RETRY = '{{replace_regex(RETRY, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $retry = $p.RETRY
    $retryArg = @(); if ($retry) { $retryArg = @('--retry') }
    $PSNativeCommandUseErrorActionPreference = $false
    $rc = 0
    foreach ($i in 1..10) {
        $global:LASTEXITCODE = 0
        {{TRUSTED}} $topic feature-run $topic @retryArg
        $rc = $LASTEXITCODE
        if ($rc -ne 75) { break }
    }
    exit $rc

# bring the chain branches up to date after merging a chain PR or hand-fixing a lower chain
#   just restack TOPIC=<name>   (in the feature worktree, clean tree)
[unix]
[positional-arguments]
[group('workflow')]
restack *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just restack TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" restack "$topic" | jq -r '.summary'

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
restack *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just restack TOPIC=<name>' -Positional @('TOPIC!') -Named @() -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    $PSNativeCommandUseErrorActionPreference = $false
    $out = {{TRUSTED}} $topic restack $topic
    $rc = $LASTEXITCODE
    $out | jq -r '.summary'
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    exit $rc

# re-apply chain and feature links on GitHub: issue ↔ PR, sub-issues, blocked-by, milestones,
# board cards and fields where the host has a board, step checklists. Safe to re-run.
#   just gh-sync TOPIC=<name>   (in the feature worktree)
[unix]
[positional-arguments]
[group('workflow')]
gh-sync *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just gh-sync TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" gh-sync "$topic" | jq -r '.summary'

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
gh-sync *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just gh-sync TOPIC=<name>' -Positional @('TOPIC!') -Named @() -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
    $PSNativeCommandUseErrorActionPreference = $false
    $out = {{TRUSTED}} $topic gh-sync $topic
    $rc = $LASTEXITCODE
    $out | jq -r '.summary'
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    exit $rc

# undo a step and all after it: reset the chain branch, or a revert PR once merged   just rollback TOPIC=<name> STEP=<CC-SS> [YES=1]
[unix]
[positional-arguments]
[group('workflow')]
rollback *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}; step={{quote(STEP)}}; yes={{quote(YES)}}
    args_parse 'usage: just rollback TOPIC=<name> STEP=<CC-SS> [YES=1]' 'TOPIC! STEP!' 'YES' "$@"
    {{TRUSTED}} "$topic" rollback "$topic" "$step" ${yes:+--yes}

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
rollback *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just rollback TOPIC=<name> STEP=<CC-SS> [YES=1]' -Positional @('TOPIC!','STEP!') -Named @('YES') -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}'; STEP = '{{replace_regex(STEP, "(['‘’‚‛])", "${1}${1}")}}'; YES = '{{replace_regex(YES, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $step = $p.STEP
    $yes = $p.YES
    $yesArg = @(); if ($yes) { $yesArg = @('--yes') }
    $PSNativeCommandUseErrorActionPreference = $false
    {{TRUSTED}} $topic rollback $topic $step @yesArg
    exit $LASTEXITCODE

# apply a human step's deps: and version: and commit them   just step-deps TOPIC=<name> STEP=<CC-SS>
[unix]
[positional-arguments]
[group('workflow')]
step-deps *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}; step={{quote(STEP)}}
    args_parse 'usage: just step-deps TOPIC=<name> STEP=<CC-SS>' 'TOPIC! STEP!' '' "$@"
    {{AGENTCTL}} step-deps "$topic" "$step"

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
step-deps *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just step-deps TOPIC=<name> STEP=<CC-SS>' -Positional @('TOPIC!','STEP!') -Named @() -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}'; STEP = '{{replace_regex(STEP, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $step = $p.STEP
    $PSNativeCommandUseErrorActionPreference = $false
    {{AGENTCTL}} step-deps $topic $step
    exit $LASTEXITCODE

# after feat-<topic> merged into dev: close issues, delete chain + feature branches, remove the worktree
#   just feature-finish TOPIC=<name> [YES=1]   (from the main checkout)
[unix]
[positional-arguments]
[group('workflow')]
feature-finish *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}; yes={{quote(YES)}}
    args_parse 'usage: just feature-finish TOPIC=<name> [YES=1]' 'TOPIC!' 'YES' "$@"
    {{TRUSTED}} "$topic" feature-finish "$topic" ${yes:+--yes}

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
feature-finish *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just feature-finish TOPIC=<name> [YES=1]' -Positional @('TOPIC!') -Named @('YES') -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}'; YES = '{{replace_regex(YES, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $yes = $p.YES
    $yesArg = @(); if ($yes) { $yesArg = @('--yes') }
    $PSNativeCommandUseErrorActionPreference = $false
    {{TRUSTED}} $topic feature-finish $topic @yesArg
    exit $LASTEXITCODE

# land a reviewed feature: merge its chain PRs bottom-up (restack after each), squash-merge
# feat-<topic> into dev, gh-sync, pull dev in the main checkout, then feature-finish there
#   just feature-land TOPIC=<name> [YES=1]   (in the feature worktree, clean tree)
[unix]
[positional-arguments]
[group('workflow')]
feature-land *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(source_directory() / "args.zsh")}}
    topic={{quote(TOPIC)}}; yes={{quote(YES)}}
    args_parse 'usage: just feature-land TOPIC=<name> [YES=1]' 'TOPIC!' 'YES' "$@"
    feat="feat-$topic"
    main="$(cd {{quote(justfile_directory() / MAIN_CHECKOUT)}} && pwd)"
    # GitHub recomputes mergeability after a push; retry briefly before giving up
    merge_pr() {
      local pr=$1 how=$2 i
      for i in 1 2 3 4 5 6; do
        gh pr merge "$pr" "$how" && return 0
        echo "  merge of #$pr refused (attempt $i), retrying in 10 s" >&2; sleep 10
      done
      echo "could not merge #$pr — fix it on GitHub, then re-run just feature-land TOPIC=$topic" >&2
      return 1
    }
    chains=(${(f)"$(gh pr list --base "$feat" --state open --limit 100 \
      --json number,headRefName --jq '.[] | "\(.headRefName) \(.number)"' | sort)"})
    # only the bottom chain targets feat-<topic>; restack retargets the next one after each merge
    while ((${#chains[@]})); do
      read -r head pr <<<"${chains[1]}"
      [[ "$head" == "$feat--"* ]] || { echo "unexpected PR #$pr ($head) into $feat" >&2; exit 1; }
      echo "== merge chain $head (#$pr) into $feat"
      merge_pr "$pr" --merge
      echo "== restack"
      just restack TOPIC="$topic"
      chains=(${(f)"$(gh pr list --base "$feat" --state open --limit 100 \
        --json number,headRefName --jq '.[] | "\(.headRefName) \(.number)"' | sort)"})
    done
    left=$(FEAT="$feat" gh pr list --state open --limit 100 --json headRefName \
      --jq '[.[] | select(.headRefName | startswith(env.FEAT + "--"))] | length')
    [[ "$left" == 0 ]] || { echo "$left chain PR(s) of $topic still open and not on $feat" >&2; exit 1; }
    fpr=$(gh pr list --head "$feat" --base dev --state open --json number --jq '.[0].number // empty')
    if [[ -n "$fpr" ]]; then
      echo "== squash-merge $feat (#$fpr) into dev"
      merge_pr "$fpr" --squash
    elif [[ -z "$(gh pr list --head "$feat" --base dev --state merged --json number --jq '.[0].number // empty')" ]]; then
      echo "no open or merged PR $feat → dev" >&2; exit 1
    fi
    echo "== gh-sync"
    just gh-sync TOPIC="$topic"
    echo "== update dev in $main"
    [[ "$(git -C "$main" branch --show-current)" == dev ]] || { echo "$main is not on dev" >&2; exit 1; }
    git -C "$main" pull --ff-only
    echo "== feature-finish"
    cd "$main" && just feature-finish TOPIC="$topic" ${yes:+YES=1}

[windows]
[positional-arguments]
[script("pwsh", "-NoLogo", "-NoProfile")]
[group('workflow')]
feature-land *ARGS:
    $ErrorActionPreference = 'Stop'
    $PSNativeCommandUseErrorActionPreference = $true
    . '{{replace_regex(source_directory() / "args.ps1", "(['‘’‚‛])", "${1}${1}")}}'
    $p = Read-Args -Usage 'usage: just feature-land TOPIC=<name> [YES=1]' -Positional @('TOPIC!') -Named @('YES') -Defaults @{ TOPIC = '{{replace_regex(TOPIC, "(['‘’‚‛])", "${1}${1}")}}'; YES = '{{replace_regex(YES, "(['‘’‚‛])", "${1}${1}")}}' } -Rest $args
    $topic = $p.TOPIC
    $yes = $p.YES
    $feat = "feat-$topic"
    $main = (Resolve-Path '{{replace_regex(justfile_directory() / MAIN_CHECKOUT, "(['‘’‚‛])", "${1}${1}")}}').Path
    $PSNativeCommandUseErrorActionPreference = $false
    function Check { if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE } }
    function Merge-Pr([string]$pr, [string]$how) {
        foreach ($i in 1..6) {
            gh pr merge $pr $how
            if ($LASTEXITCODE -eq 0) { return $true }
            [Console]::Error.WriteLine("  merge of #$pr refused (attempt $i), retrying in 10 s")
            Start-Sleep -Seconds 10
        }
        [Console]::Error.WriteLine("could not merge #$pr - fix it on GitHub, then re-run just feature-land TOPIC=$topic")
        return $false
    }
    function Get-Chains {
        $json = gh pr list --base $feat --state open --limit 100 --json number,headRefName
        Check
        $lines = @(@($json | ConvertFrom-Json) | ForEach-Object { "$($_.headRefName) $($_.number)" })
        [Array]::Sort($lines, [StringComparer]::Ordinal)
        return ,$lines
    }
    $chains = Get-Chains
    while ($chains.Count -gt 0) {
        $head, $pr = $chains[0] -split '\s+', 2
        if (-not $head.StartsWith("${feat}--", [StringComparison]::Ordinal)) { [Console]::Error.WriteLine("unexpected PR #$pr ($head) into $feat"); exit 1 }
        Write-Output "== merge chain $head (#$pr) into $feat"
        if (-not (Merge-Pr $pr '--merge')) { exit 1 }
        Write-Output '== restack'
        just restack "TOPIC=$topic"
        Check
        $chains = Get-Chains
    }
    $json = gh pr list --state open --limit 100 --json headRefName
    Check
    $left = @(@($json | ConvertFrom-Json) | Where-Object { $_.headRefName.StartsWith("${feat}--", [StringComparison]::Ordinal) }).Count
    if ($left -ne 0) { [Console]::Error.WriteLine("$left chain PR(s) of $topic still open and not on $feat"); exit 1 }
    $json = gh pr list --head $feat --base dev --state open --json number
    Check
    $open = @(@($json | ConvertFrom-Json))
    if ($open.Count -gt 0) {
        $fpr = [string]$open[0].number
        Write-Output "== squash-merge $feat (#$fpr) into dev"
        if (-not (Merge-Pr $fpr '--squash')) { exit 1 }
    } else {
        $json = gh pr list --head $feat --base dev --state merged --json number
        Check
        if (@(@($json | ConvertFrom-Json)).Count -eq 0) { [Console]::Error.WriteLine("no open or merged PR $feat -> dev"); exit 1 }
    }
    Write-Output '== gh-sync'
    just gh-sync "TOPIC=$topic"
    Check
    Write-Output "== update dev in $main"
    $branch = git -C $main branch --show-current
    Check
    if ($branch -ne 'dev') { [Console]::Error.WriteLine("$main is not on dev"); exit 1 }
    git -C $main pull --ff-only
    Check
    Write-Output '== feature-finish'
    Set-Location $main
    $yesArg = @(); if ($yes) { $yesArg = @('YES=1') }
    just feature-finish "TOPIC=$topic" @yesArg
    exit $LASTEXITCODE

# median steps/day of the finished features, and the rate to plan with
[unix]
[group('workflow')]
estimates:
    {{AGENTCTL}} estimates | jq -r '.summary'

[windows]
[group('workflow')]
estimates:
    $out = {{AGENTCTL}} estimates; $rc = $LASTEXITCODE; $out | jq -r '.summary'; if ($rc) { exit $rc }; exit $LASTEXITCODE
