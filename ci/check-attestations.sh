#!/usr/bin/env bash
# Fail unless a pushed index carries both an SPDX SBOM and SLSA provenance.
#
#   ci/check-attestations.sh <repo>@<index-digest>
#
# Reads two manifests, no blobs: the index, and each attestation manifest in it,
# whose layers name their predicate types.
#
# A registry can answer "not found" for a moment after a push. That alone is
# polled, on ci/await-digest.sh's schedule: after 0, 2, 5, 10, 20 and 30 seconds.
#
# Env: AWAIT_DELAYS (seconds before each poll, default "0 2 5 10 20 30").
set -euo pipefail
[ "$#" -eq 1 ] || { echo "usage: $0 <repo>@<index-digest>" >&2; exit 2; }
ref="$1"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
err="$(mktemp)"
trap 'rm -f "$err"' EXIT
read -ra delays <<<"${AWAIT_DELAYS:-0 2 5 10 20 30}"
raw() {
  local delay out
  for delay in "${delays[@]}"; do
    sleep "$delay"
    if out="$("$HERE/retry.sh" docker buildx imagetools inspect "$1" --raw 2>"$err")"; then
      printf '%s\n' "$out"
      return 0
    fi
    cat "$err" >&2
    grep -q ': not found$' "$err" || return 1
  done
  echo "FAIL: $1 is still not found after ${#delays[@]} polls" >&2
  return 1
}
index="$(raw "$ref")"
types=""
for d in $(jq -r '.manifests[]? | select(.annotations["vnd.docker.reference.type"] == "attestation-manifest") | .digest' <<<"$index"); do
  attestation="$(raw "${ref%@*}@$d")"
  types+="$(jq -r '.layers[].annotations["in-toto.io/predicate-type"]' <<<"$attestation")"$'\n'
done
grep -q '^https://spdx\.dev/Document' <<<"$types" && grep -q '^https://slsa\.dev/provenance/' <<<"$types" \
  || { echo "FAIL: $ref does not carry both an SBOM and provenance" >&2; exit 1; }
