#!/usr/bin/env zsh
# Run a package's tests and print a compact mocktail-migration failure fingerprint.
# Usage: mocktail_check.sh packages/core
set -u -o pipefail
pkg="$1"
log="/tmp/mt_$(basename "$pkg").log"
( cd "$pkg" && flutter test ) > "$log" 2>&1
ec=$?
print -r -- "=== $pkg  (exit $ec) ==="
grep -E "All tests passed|Some tests failed" "$log" | tail -1
if [ "$ec" -ne 0 ]; then
  echo "-- fallback types needed --"
  grep -oE "parameter of type \`[A-Za-z0-9_<>]+\`|valid \`[A-Za-z0-9_<>]+\`" "$log" | sort | uniq -c
  echo "-- unstubbed mock methods (MockX.method) --"
  grep -oE "Mock[A-Za-z0-9_]+\.[a-zA-Z]+" "$log" | sort | uniq -c
  echo "-- compile/other errors --"
  grep -E "Error:" "$log" | sed -E 's/^ +//' | sort | uniq -c | head -30
  echo "-- failing files --"
  grep -oE "test/[A-Za-z0-9_/]+_test\.dart[: ]" "$log" | sed -E 's/[: ]$//' | sort | uniq -c
  echo "log: $log"
fi
