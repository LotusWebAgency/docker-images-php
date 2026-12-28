#!/usr/bin/env bash
# Fail unless a pushed index carries both an SPDX SBOM and SLSA provenance.
#
#   ci/check-attestations.sh <repo>@<index-digest>
#
# Reads two manifests, no blobs: the index, and each attestation manifest in it,
# whose layers name their predicate types.
set -euo pipefail
[ "$#" -eq 1 ] || { echo "usage: $0 <repo>@<index-digest>" >&2; exit 2; }
ref="$1"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
raw() { "$HERE/retry.sh" docker buildx imagetools inspect "$1" --raw; }
index="$(raw "$ref")"
types=""
for d in $(jq -r '.manifests[]? | select(.annotations["vnd.docker.reference.type"] == "attestation-manifest") | .digest' <<<"$index"); do
  attestation="$(raw "${ref%@*}@$d")"
  types+="$(jq -r '.layers[].annotations["in-toto.io/predicate-type"]' <<<"$attestation")"$'\n'
done
grep -q '^https://spdx\.dev/Document' <<<"$types" && grep -q '^https://slsa\.dev/provenance/' <<<"$types" \
  || { echo "FAIL: $ref does not carry both an SBOM and provenance" >&2; exit 1; }
