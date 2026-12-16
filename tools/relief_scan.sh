#!/usr/bin/env bash
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(dirname "$HERE")"
REPO="$(cd "$MOD/../.." && pwd)"
[ "$#" -gt 0 ] || set -- firered leafgreen emerald
CHUNKS="${CHUNKS:-4}"
LOGS="$REPO/.bazinga/voxel/scan"
fail=0

mkdir -p "$LOGS"
for VERSION in "$@"; do
  for ((n = 1; n <= CHUNKS; n++)); do
    cid="sv69scan-$VERSION-$n"
    log="$LOGS/${VERSION}_$n.log"
    if ! python3 "$REPO/.bazinga/BSA/idcopy.py" copy "g1r-$VERSION" "$cid" >/dev/null; then
      echo "relief_scan: $VERSION chunk $n: identity copy failed"; fail=1; continue
    fi
    (cd "$REPO" && SV69_SCAN_CHUNK="$n/$CHUNKS" \
      tools/run_driver.sh "$VERSION" "$cid" mods/supervoxel69/tests/drivers/sv69_model_relief_poke.lua) > "$log" 2>&1
    rc=$?
    grep -E "^\[scan\]|^(PASS|FAIL) " "$log"
    echo "relief_scan: $VERSION chunk $n/$CHUNKS rc=$rc"
    [ "$rc" -eq 0 ] || fail=1
    python3 "$REPO/.bazinga/BSA/idcopy.py" delete "$cid" >/dev/null
  done
done

echo "relief_scan: $* -> $LOGS ($([ $fail -eq 0 ] && echo PASS || echo FAIL))"
exit $fail
