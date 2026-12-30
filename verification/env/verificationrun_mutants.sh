#!/bin/sh
# Injected-bug runs (R-088): builds the testbench against each copy of the RTL in mutants/ (legacy_tools/mutate.py make)
# with the test group listed in verificationmutants.txt. A bug is caught when the run reports a failure or does not finish
# in time. usage: verificationrun_mutants.sh [ids...]   result table: logs/mutants.txt
# Environment: see verificationbuild.sh; PAR = parallel jobs (default 4). The builds stay in build/ (target clean).
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${I2S_OUT:-$HERE}
TAB="$OUT/logs/mutants.txt"
if [ "$1" = "--job" ]; then   # --job ID GROUP args...
  id=$2; g=$3; shift 3
  if ! sh "$HERE/verificationbuild.sh" "mut_$id" "--rtl=$OUT/mutants/$id/rtl" "--group=$g" "$@" > /dev/null; then echo "$id group $g : BUILD-FAILED" >> "$TAB"; exit 0; fi
  L="$OUT/logs/mutants/$id.log"
  timeout 600 "$OUT/build/mut_$id/Vtb_i2s" +TEST=ALL +SEED=1 +N=10 +AFIFO_MSYNC_SEED=1 +AFIFO_MSYNC_EN=1 +RSTSYNC_MSYNC_SEED=1 > "$L" 2>&1
  rc=$?
  r=SURVIVED
  if [ $rc -eq 124 ] || grep -qE "CHECK FAIL|ASSERT FAIL|MODEL FAIL|^TIMEOUT" "$L"; then r=CAUGHT; fi
  echo "$id group $g : $r | $(grep -m1 -E 'CHECK FAIL|ASSERT FAIL|MODEL FAIL|^TIMEOUT' "$L" | cut -c1-150)" >> "$TAB"
  exit 0
fi
mkdir -p "$OUT/logs/mutants"
: > "$TAB"
LIST="$OUT/logs/mutant_jobs.txt"
if [ $# -eq 0 ]; then grep -v '^#' "$HERE/verificationmutants.txt" > "$LIST"
else : > "$LIST"; for id in "$@"; do grep "^$id " "$HERE/verificationmutants.txt" >> "$LIST"; done; fi
xargs -P "${PAR:-4}" -L1 sh "$HERE/verificationrun_mutants.sh" --job < "$LIST"
echo "caught: $(grep -c ': CAUGHT' "$TAB") of $(grep -c ' group ' "$TAB")" | tee -a "$TAB"
