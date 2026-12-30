#!/bin/sh
# Full regression of the APB I2S testbench. usage: verificationregress.sh [quick]
#   cdc     : metastability model with seeds 1, 2, 3 and the synthesis branch (logs/cdc/)
#   matrix  : build configurations of the design parameters (logs/matrix/)
#   illegal : illegal parameter sets are rejected at elaboration (logs/illegal.txt)
# The test groups A to Q are built and run separately, PAR of them at the same time. logs/summary.txt has one line per run;
# the exit code is 0 only when every run passed. An assertion that a group does not reach is counted in the log of that
# group as "never exercised"; another group may reach it. The builds stay in build/ (see the target clean).
# Environment: see verificationbuild.sh; N = iterations of the random test (default 20); GRPS = test groups (default all);
#              PAR = parallel jobs (default 4)
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${I2S_OUT:-$HERE}
SUM="$OUT/logs/summary.txt"
N=${N:-20}
if [ "$1" = "--job" ]; then   # --job DIR NAME GROUP SEEDS args...   one build and its runs
  dir=$2; nm=$3; g=$4; seeds=$5; shift 5
  if ! sh "$HERE/verificationbuild.sh" "${nm}_$g" "--group=$g" "$@" > /dev/null; then echo "$nm group $g : BUILD FAILED" >> "$SUM"; exit 0; fi
  for s in $(echo "$seeds" | tr ',' ' '); do
    L="$OUT/logs/$dir/${nm}_${g}_seed$s.log"
    MS="+AFIFO_MSYNC_SEED=$s +AFIFO_MSYNC_EN=1 +RSTSYNC_MSYNC_SEED=$s"
    [ "$nm" = "full_syn" ] && MS=""
    "$OUT/build/${nm}_$g/Vtb_i2s" +TEST=ALL +SEED=$s +N=$N $MS > "$L" 2>&1
    v=FAILED
    grep -q "failed checks: 0," "$L" && ! grep -qE "ASSERT FAIL|CHECK FAIL|MODEL FAIL|^TIMEOUT" "$L" && v=PASSED
    echo "$nm group $g seed $s : $v | $(grep -E '^checks:' "$L" | tail -1)" >> "$SUM"
  done
  exit 0
fi
mkdir -p "$OUT/logs/cdc" "$OUT/logs/matrix"
: > "$SUM"
LIST="$OUT/logs/jobs.txt"
: > "$LIST"
cfg() {   # dir name seeds args...
  d=$1; nm=$2; sd=$3; shift 3
  for g in ${GRPS:-A B C D E F G H I J K L M N O P Q}; do echo "$d $nm $g $sd $*" >> "$LIST"; done
}
cfg cdc full 1,2,3
cfg cdc full_syn 1 --syn
if [ "$1" != "quick" ]; then
  cfg matrix lines2  1 -GLINES=2 -GDEPTH=8
  cfg matrix dual    1 -GLINES=4 -GDEPTH=64
  cfg matrix mic     1 -GTX_EN=0 -GLINES=4 -GDEPTH=32 -GMASTER_EN=0 -GONDEM_EN=0
  cfg matrix min     1 -GFMT_EXT_EN=0 -GMAX_SLOTS=2 -GPACK_EN=0 -GMASTER_EN=0 -GONDEM_EN=0 -GTRI_EN=0 -GHUNG_EN=0 -GDMA_EN=0 -GDEPTH=4
  cfg matrix rxonly  1 -GTX_EN=0
  cfg matrix txonly  1 -GRX_EN=0
  cfg matrix sync3   1 -GSYNC_DEPTH=3
  cfg matrix off     1 -GLINE_EN=0 -GAUD_EN=0 -GLPBK_EN=0
fi
# a blank at the end of a line would join it with the next one (xargs -L)
sed 's/ *$//' "$LIST" | xargs -P "${PAR:-4}" -L1 sh "$HERE/verificationregress.sh" --job
if [ "$1" != "quick" ]; then sh "$HERE/verificationillegal.sh" | tee "$OUT/logs/illegal.txt" | tail -1 >> "$SUM"; fi
bad=$(grep -c "FAILED" "$SUM")
echo "runs not passed: $bad" | tee -a "$SUM"
[ "$bad" -eq 0 ]
