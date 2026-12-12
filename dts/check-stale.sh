#!/bin/bash
# Fingerprint the DT sources so the ROM build can refuse a stale blob.
#
# Content hashes, not mtimes: a fresh checkout has meaningless timestamps, and
# the build host and a developer's machine must agree. git hash-object applies
# the repo's line-ending filters, so a CRLF Windows clone and an LF build host
# produce the same value.
#
#   check-stale.sh --write   record the current sources (called by build.sh)
#   check-stale.sh           exit 1 when the sources no longer match the record
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(dirname "$HERE")
STAMP="$ROOT/prebuilt/.dts-stamp"

hash_now() {
    cd "$HERE"
    find . -type f \( -name '*.dts' -o -name '*.dtsi' -o -name '*.dtso' \) \
        | LC_ALL=C sort \
        | while read -r f; do printf '%s ' "$f"; git hash-object -- "$f"; done \
        | sha256sum | cut -d' ' -f1
}

case "${1:-check}" in
--write)
    hash_now > "$STAMP"
    ;;
check)
    want=$(cat "$STAMP" 2>/dev/null || true)
    got=$(hash_now)
    if [ "$want" != "$got" ]; then
        echo "dts/ no longer matches prebuilt/dtbs/sky.dtb and prebuilt/dtbo.img" >&2
        echo "  recorded $want" >&2
        echo "  current  $got" >&2
        exit 1
    fi
    ;;
*)
    echo "usage: $0 [--write]" >&2
    exit 2
    ;;
esac
