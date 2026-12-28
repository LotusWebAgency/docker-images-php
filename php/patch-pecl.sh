#!/usr/bin/env bash
# Applies deps/patches/php-<version>/ext-<name>-<release>/ to an unpacked PECL
# package. A patch directory for another release of the same extension fails the
# build, so a lock bump cannot silently leave its patches behind.
set -euo pipefail
PHP_VERSION="${1:?usage: patch-pecl.sh <php-version> <name> <release> <dir>}"
NAME="${2:?}" RELEASE="${3:?}" DIR="${4:?}"
base="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../patches/php-${PHP_VERSION}"

for pdir in "$base/ext-${NAME}-"*/; do
  [ -d "$pdir" ] || continue
  if [ "${pdir%/}" != "$base/ext-${NAME}-${RELEASE}" ]; then
    echo "$NAME $RELEASE: patches are for another release: ${pdir}" >&2
    exit 1
  fi
  n=0
  for p in "$pdir"*.patch; do
    patch -d "$DIR" -p1 --batch --forward --fuzz=0 < "$p"
    n=$((n + 1))
  done
  echo "$NAME $RELEASE: applied $n patch(es) from deps/patches"
done
