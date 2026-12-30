#!/bin/sh
# usage: verificationbuild.sh NAME [--group=<A..Q>] [--syn] [--cov] [--wave] [--rtl=<folder>] [verilator args such as -GLINES=2]
# Builds tb_i2s with the design files of rtl/filelist.f; the testbench files are never in filelist.f. Run from any folder;
# the result is $I2S_OUT/build/NAME/Vtb_i2s and the log $I2S_OUT/logs/build_NAME.log.
#   --group= one test group only. A build with every group is one C++ file of 23 MB, which takes the compiler very long;
#           the regression therefore builds the groups one by one
#   --syn   synthesis branch (+define+VLSIT_SYNTHESIS and the library cell models)
#   --cov   line and toggle coverage instrumentation (Verilator --coverage-line --coverage-toggle)
#   --wave  VCD tracing (Verilator --trace)
#   --rtl=  design folder with a filelist.f (default ../../rtl; used for the injected-bug runs)
# Environment: I2S_OUT   output folder (default: this folder; build/, logs/, mutants/ and waveforms_sim/ are written there)
#              CXXOPT    optimization of the C++ compiler (default -O0, the shortest build and run together)
#              ADI_I2S_V file made by verificationadi.sh for TEST-058 (group P); without it the test is skipped
#              VERILATOR command of Verilator 5.x (default: verilator from PATH)
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${I2S_OUT:-$HERE}
RTL=$HERE/../../rtl
TB=$HERE/legacy_tb
VERILATOR=${VERILATOR:-verilator}
NAME=$1; shift
EXTRA=""
# Controller of Analog Devices for TEST-058: converted by verificationadi.sh, not part of the repository
ADI=""
if [ -n "$ADI_I2S_V" ] && [ -f "$ADI_I2S_V" ]; then ADI="+define+ADI_MODEL $ADI_I2S_V"; fi
while [ $# -gt 0 ]; do
  case "$1" in
    --group=*) EXTRA="$EXTRA +define+GRP_SEL +define+GRP_${1#--group=}"; shift ;;
    --syn) EXTRA="$EXTRA +define+VLSIT_SYNTHESIS -y $HERE/../../../000_Common/rtl_cells +libext+.sv"; shift ;;
    --cov) EXTRA="$EXTRA --coverage-line --coverage-toggle"; shift ;;
    --wave) EXTRA="$EXTRA --trace"; shift ;;
    --rtl=*) RTL=${1#--rtl=}; shift ;;
    *) break ;;
  esac
done
mkdir -p "$OUT/build" "$OUT/logs"
rm -rf "$OUT/build/$NAME"
cd "$RTL" || exit 1
"$VERILATOR" --binary --timing --assert -Wno-fatal -Wno-lint -Wno-style -j "${JOBS:-2}" --output-split 4000 \
  --output-split-cfuncs 400 -O1 -MAKEFLAGS "OPT_FAST=${CXXOPT:--O0} OPT_SLOW=-O0 OPT_GLOBAL=-O1" --top-module tb_i2s --Mdir "$OUT/build/$NAME" $EXTRA \
  -f filelist.f -I"$TB" "$TB/i2s_apb_chk.sv" "$TB/i2s_dev.sv" "$TB/i2s_reg_model.sv" "$TB/i2s_dma_model.sv" $TB/dev_*.sv $ADI "$TB/tb_i2s.sv" "$@" \
  > "$OUT/logs/build_$NAME.log" 2>&1
RC=$?
grep -E "^%Error" "$OUT/logs/build_$NAME.log" | head -20
echo "build $NAME exit $RC"
exit $RC
