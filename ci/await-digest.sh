#!/usr/bin/env bash
# Wait until a reference resolves to a digest, by HEAD (not a pull).
#
#   ci/await-digest.sh <ref> <digest>
#
# A registry can answer 404, or still the previous digest, for a moment after a
# copy or a tag write. Those two are polled: after 0, 2, 5, 10, 20 and 30
# seconds. Every HEAD runs under ci/retry.sh (429, 5xx, network); any other
# failure (401, 403, ...) ends at once.
#
# Env: REGCTL, AWAIT_DELAYS (seconds before each poll, default "0 2 5 10 20 30").
set -euo pipefail
[ "$#" -eq 2 ] || { echo "usage: $0 <ref> <digest>" >&2; exit 2; }
ref="$1" want="$2"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGCTL="${REGCTL:-regctl}"
err="$(mktemp)"
trap 'rm -f "$err"' EXIT

seen='was not polled'
read -ra delays <<<"${AWAIT_DELAYS:-0 2 5 10 20 30}"
for delay in "${delays[@]}"; do
  sleep "$delay"
  if got="$("$HERE/retry.sh" "$REGCTL" manifest head "$ref" 2>"$err")"; then
    [ "$got" != "$want" ] || exit 0
    seen="resolves to ${got:-nothing}"
  elif grep -q '\[http 404\]' "$err"; then
    seen='does not exist'
  else
    cat "$err" >&2
    echo "FAIL: cannot tell where $ref points" >&2
    exit 1
  fi
done
echo "FAIL: $ref $seen after ${#delays[@]} polls, expected $want" >&2
exit 1
