#!/usr/bin/env bash
# usage: tools/frlg_spec_check.sh <area> [building]   (VERSION=leafgreen to shoot LeafGreen)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
MOD="$(dirname "$HERE")"
REPO="$(cd "$MOD/../.." && pwd)"
AREA="${1:?usage: tools/frlg_spec_check.sh <area> [building]}"
ONLY="${2:-}"
VERSION="${VERSION:-firered}"
SHOTS="$REPO/.bazinga/voxel/shots/frlg/$AREA"
BUILD="$REPO/.bazinga/voxel/frlg_tree/areas/$AREA/buildings"
ID="sv3chk-$AREA-$VERSION"
CHUNK="${CHUNK:-25}"
fail=0

mkdir -p "$SHOTS"
PREVIEW=0
[ -n "$ONLY" ] && PREVIEW=1
args=(--area "$AREA" --report "$SHOTS/report.json")
[ "$PREVIEW" = 1 ] && args+=(--preview)
[ -n "$ONLY" ] && args+=(--only "$ONLY")
python3 "$HERE/frlg_models.py" "${args[@]}" | tee "$SHOTS/generate.log"
[ "${PIPESTATUS[0]}" -eq 0 ] || fail=1

sargs=(--stops --area "$AREA")
[ -n "$ONLY" ] && sargs+=(--only "$ONLY")
STOPS="$(python3 "$HERE/frlg_models.py" "${sargs[@]}")"
src=$?
STOPS="${STOPS##*$'\n'}"
[ "$src" -eq 0 ] && [ -n "$STOPS" ] || { echo "frlg_spec_check: no driver stops"; fail=1; STOPS=""; }
[ "$PREVIEW" = 1 ] && python3 - "$BUILD" "$SHOTS" "$STOPS" <<'PY'
import os, re, shutil, sys
build, shots, stops = sys.argv[1:4]
names = {s.rsplit(":", 1)[-1] for s in stops.split(",") if s}
for base in os.listdir(build):
    if base.endswith(".png") and re.sub(r"[^0-9A-Za-z]", "", base.rsplit("_", 1)[0]) in names:
        shutil.copy(os.path.join(build, base), os.path.join(shots, "model_" + base))
PY

if [ "$fail" -eq 0 ] && [ -n "$STOPS" ]; then
  : > "$SHOTS/driver.log"
  IFS=',' read -r -a all <<< "$STOPS"
  n=0
  for ((i = 0; i < ${#all[@]}; i += CHUNK)); do
    part="$(IFS=','; echo "${all[*]:i:CHUNK}")"
    n=$((n + 1))
    cid="$ID-$n"
    if ! python3 "$REPO/.bazinga/BSA/idcopy.py" copy "g1r-$VERSION" "$cid" >/dev/null; then
      echo "frlg_spec_check: chunk $n: identity copy failed"; fail=1; continue
    fi
    (cd "$REPO" && SV3_STOPS="$part" SV3_LEVELS=1 SV3_FLAT=1 \
      tools/run_driver.sh "$VERSION" "$cid" .bazinga/voxel/drivers/gen3_smoke.lua "$SHOTS") > "$SHOTS/driver_$n.log" 2>&1
    rc=$?
    cat "$SHOTS/driver_$n.log" >> "$SHOTS/driver.log"
    grep "\[sv3\]" "$SHOTS/driver_$n.log"
    sub=("${all[@]:i:CHUNK}")
    echo "frlg_spec_check: chunk $n (stops $((i + 1))-$((i + ${#sub[@]})) of ${#all[@]}) rc=$rc"
    [ "$rc" -eq 0 ] || fail=1
    python3 "$REPO/.bazinga/BSA/idcopy.py" delete "$cid" >/dev/null
  done
fi

echo "frlg_spec_check: $AREA ${ONLY:-all} -> $SHOTS ($([ $fail -eq 0 ] && echo PASS || echo FAIL))"
exit $fail
