#!/bin/sh
# Qualifies the verification models (i2s_dev, lpbk_predict) with known answers and wrong patterns, without the design.
# Output: $I2S_OUT/logs/qual.log; the exit code is 0 only when every check passed. Environment: see verificationbuild.sh.
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${I2S_OUT:-$HERE}
mkdir -p "$OUT/build" "$OUT/logs"
rm -rf "$OUT/build/qual"
"${VERILATOR:-verilator}" --binary --timing -Wno-fatal -Wno-lint -Wno-style -j "${JOBS:-2}" -MAKEFLAGS "OPT_FAST=-O0 OPT_SLOW=-O0" \
  --top-module tb_i2s_dev_qual --Mdir "$OUT/build/qual" -I"$HERE/legacy_tb" "$HERE/legacy_tb/i2s_dev.sv" \
  "$HERE/legacy_tb/tb_i2s_dev_qual.sv" > "$OUT/logs/build_qual.log" 2>&1 || { tail -5 "$OUT/logs/build_qual.log"; exit 1; }
"$OUT/build/qual/Vtb_i2s_dev_qual" > "$OUT/logs/qual.log" 2>&1
cat "$OUT/logs/qual.log"
grep -q "failed: 0" "$OUT/logs/qual.log" && ! grep -q "QUAL FAIL" "$OUT/logs/qual.log"
