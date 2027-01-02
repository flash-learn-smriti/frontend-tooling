# The feature workflow on this repo itself: the same recipes the frontend has, without Windows variants
# (chains need the Linux gate sandbox). Arguments go as KEY=value, or positionally in the order shown.

# scaffold docs/specs/<name>/requirements.md from the template, on a feature branch only
# (feature-start already does this; refuses main and dev)
#   just spec NAME=<snake_case> [ISSUE=<n>]   (or: just spec <name> [<issue>])
[unix]
[positional-arguments]
[group('workflow')]
spec *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    name={{quote(NAME)}}; issue={{quote(ISSUE)}}
    args_parse 'usage: just spec NAME=<snake_case> [ISSUE=<n>]' 'NAME! ISSUE' '' "$@"
    {{AGENTCTL}} new-spec "$name" $issue

# validate a plan's plan.md and step frontmatter   just plan-check TOPIC=<name>
[unix]
[positional-arguments]
[group('workflow')]
plan-check *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just plan-check TOPIC=<name>' 'TOPIC!' '' "$@"
    {{AGENTCTL}} plan-check "$topic"

# refresh the Progress block + Status of a spec's requirements.md   just progress TOPIC=<name>
[unix]
[positional-arguments]
[group('workflow')]
progress *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just progress TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" progress "$topic"

# worktree ../tooling-wk-<topic> on feat-<topic> from origin/dev, spec committed on it, pub get, codegen,
# agentctl's line coverage recorded as the spec's coverage_floor
#   just feature-start TOPIC=<name> [ISSUE=<n>] [FORCE=1]   (run from the main checkout)
#   FORCE=1 starts although a feature the issue depends on is still open
[unix]
[positional-arguments]
[group('workflow')]
feature-start *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}; issue={{quote(ISSUE)}}; force={{quote(FORCE)}}
    args_parse 'usage: just feature-start TOPIC=<name> [ISSUE=<n>] [FORCE=1]' 'TOPIC! ISSUE' 'FORCE' "$@"
    {{AGENTCTL}} feature-start "$topic" $issue --self-hosting ${force:+--force}

# commit the plan, create chain sub-issues and labels, open the draft feature PR into dev
#   just publish-plan TOPIC=<name>   (in the feature worktree)
[unix]
[positional-arguments]
[group('workflow')]
publish-plan *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just publish-plan TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" publish-plan "$topic"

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
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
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

# what a chain run is doing: agent, gate, sleeping (until when), or DEAD; exit 1 when DEAD
#   just status TOPIC=<name>
[unix]
[positional-arguments]
[group('workflow')]
status *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just status TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" status "$topic"

# run every chain that isn't ready or merged, in order, stopping at the first failure
# RETRY=1 runs a halted chain again although nothing changed since its halt
#   just feature-run TOPIC=<name> [RETRY=1]   (in the feature worktree; re-run to resume)
[unix]
[positional-arguments]
[group('workflow')]
feature-run *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}; retry={{quote(RETRY)}}
    args_parse 'usage: just feature-run TOPIC=<name> [RETRY=1]' 'TOPIC!' 'RETRY' "$@"
    # 75: a restack changed agentctl itself; start the new code, at most 10 times
    rc=0
    for _ in $(seq 10); do
      rc=0; {{TRUSTED}} "$topic" feature-run "$topic" ${retry:+--retry} || rc=$?
      [[ $rc -eq 75 ]] || break
    done
    exit $rc

# bring the chain branches up to date after merging a chain PR or hand-fixing a lower chain
#   just restack TOPIC=<name>   (in the feature worktree, clean tree)
[unix]
[positional-arguments]
[group('workflow')]
restack *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just restack TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" restack "$topic" | jq -r '.summary'

# re-apply chain and feature links on GitHub: issue ↔ PR, sub-issues, blocked-by, milestones,
# step checklists. Safe to re-run.
#   just gh-sync TOPIC=<name>   (in the feature worktree)
[unix]
[positional-arguments]
[group('workflow')]
gh-sync *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}
    args_parse 'usage: just gh-sync TOPIC=<name>' 'TOPIC!' '' "$@"
    {{TRUSTED}} "$topic" gh-sync "$topic" | jq -r '.summary'

# undo a step and all after it: reset the chain branch, or a revert PR once merged   just rollback TOPIC=<name> STEP=<CC-SS> [YES=1]
[unix]
[positional-arguments]
[group('workflow')]
rollback *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}; step={{quote(STEP)}}; yes={{quote(YES)}}
    args_parse 'usage: just rollback TOPIC=<name> STEP=<CC-SS> [YES=1]' 'TOPIC! STEP!' 'YES' "$@"
    {{TRUSTED}} "$topic" rollback "$topic" "$step" ${yes:+--yes}

# apply a human step's deps: and version: and commit them   just step-deps TOPIC=<name> STEP=<CC-SS>
[unix]
[positional-arguments]
[group('workflow')]
step-deps *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}; step={{quote(STEP)}}
    args_parse 'usage: just step-deps TOPIC=<name> STEP=<CC-SS>' 'TOPIC! STEP!' '' "$@"
    {{AGENTCTL}} step-deps "$topic" "$step"

# land a reviewed feature: merge its chain PRs bottom-up (restack after each), squash-merge
# feat-<topic> into dev, gh-sync, pull dev in ../tooling, then feature-finish there
#   just feature-land TOPIC=<name> [YES=1]   (in the feature worktree, clean tree)
[unix]
[positional-arguments]
[group('workflow')]
feature-land *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}; yes={{quote(YES)}}
    args_parse 'usage: just feature-land TOPIC=<name> [YES=1]' 'TOPIC!' 'YES' "$@"
    feat="feat-$topic"
    main="$(cd {{quote(justfile_directory())}}/../tooling && pwd)"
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

# after feat-<topic> merged into dev: close issues, delete chain + feature branches, remove the worktree
#   just feature-finish TOPIC=<name> [YES=1]   (from the main checkout)
[unix]
[positional-arguments]
[group('workflow')]
feature-finish *ARGS:
    #!/usr/bin/env zsh
    set -euo pipefail
    source {{quote(justfile_directory() / "scripts/just_args.zsh")}}
    topic={{quote(TOPIC)}}; yes={{quote(YES)}}
    args_parse 'usage: just feature-finish TOPIC=<name> [YES=1]' 'TOPIC!' 'YES' "$@"
    {{TRUSTED}} "$topic" feature-finish "$topic" ${yes:+--yes}
