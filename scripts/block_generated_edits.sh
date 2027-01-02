#!/usr/bin/env zsh
# PreToolUse hook: stop agents from hand-editing generated files.
# Generated files are rewritten by `just codegen` / `just l10n` — change the source instead.
# The file tools are also covered by the deny rules in .claude/settings.json; this hook adds
# the reason and a best-effort check of Bash commands.
set -uo pipefail

input=$(cat)
tool=$(jq -r '.tool_name // ""' <<<"$input") || exit 2

# Suffixes produced by build_runner, injectable, hive_ce, protoc and mock generators.
gen_suffix='\.(g|freezed|config|module|gr|mock|mocks|pb|pbenum|pbjson|pbgrpc|pbserver)\.dart|\.g\.yaml'
# flutter gen-l10n output (the .arb files are the source).
gen_l10n='/lib/l10n/[A-Za-z0-9_]+\.dart'
gen_re="(${gen_suffix}|${gen_l10n})"

block() {
  echo "Blocked: '$1' is a generated file. Edit its source (annotated Dart, .arb, .proto) and run \`just codegen\` / \`just l10n\` instead." >&2
  exit 2
}

case "$tool" in
  Edit | Write | MultiEdit | NotebookEdit)
    file=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // ""' <<<"$input")
    if grep -qE "${gen_re}\$" <<<"$file"; then block "$file"; fi
    ;;
  Bash)
    # Best effort: a command that names a generated file (or a glob of them) and could write,
    # move or delete it. Reading (cat, grep, diff, ...) and the generators themselves pass.
    cmd=$(jq -r '.tool_input.command // ""' <<<"$input" |
      sed -E 's/[0-9]*>(&[0-9]+| *\/dev\/null)//g')
    writers='>|\btee\b|\bsed\b[^|;&]*(-i|--in-place)|\bperl\b[^|;&]*[[:space:]]-[a-zA-Z]*i|\bawk\b[^|;&]*-i[[:space:]]*inplace|\b(cp|mv|rm|ln|install|truncate|dd|patch|ed|ex)\b|-delete\b|\bgit\b[^|;&]*\b(checkout|restore)\b|\b(python3?|node|ruby|dart[[:space:]]+-e|php)\b'
    if grep -qE "$gen_re" <<<"$cmd" && grep -qE "$writers" <<<"$cmd"; then
      target=$(grep -oE "[^[:space:]'\"]*${gen_re}" <<<"$cmd" | head -1)
      block "$target"
    fi
    ;;
esac
exit 0
