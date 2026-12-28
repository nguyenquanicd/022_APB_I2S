#!/bin/sh
# Qualifies the verification models with known answers and wrong patterns, without the design: tb_i2s_dev_qual (i2s_dev,
# lpbk_predict) and tb_dev_qual (models of real parts, dev_*.sv).
# Output: $I2S_OUT/logs/qual.log; the exit code is 0 only when every check passed. Environment: see verificationbuild.sh.
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${I2S_OUT:-$HERE}
mkdir -p "$OUT/build" "$OUT/logs"
one() {   # top module, model files
  t=$1; shift
  rm -rf "$OUT/build/$t"
  "${VERILATOR:-verilator}" --binary --timing -Wno-fatal -Wno-lint -Wno-style -j "${JOBS:-2}" -MAKEFLAGS "OPT_FAST=-O0 OPT_SLOW=-O0" \
    --top-module "$t" --Mdir "$OUT/build/$t" -I"$HERE/legacy_tb" "$@" "$HERE/legacy_tb/$t.sv" > "$OUT/logs/build_$t.log" 2>&1 \
    || { tail -5 "$OUT/logs/build_$t.log"; echo "QUAL FAIL: $t was not built" >> "$OUT/logs/qual.log"; return; }
  "$OUT/build/$t/V$t" >> "$OUT/logs/qual.log" 2>&1
}
: > "$OUT/logs/qual.log"
one tb_i2s_dev_qual "$HERE/legacy_tb/i2s_dev.sv"
one tb_dev_qual "$HERE"/legacy_tb/dev_*.sv
cat "$OUT/logs/qual.log"
[ "$(grep -c "failed: 0" "$OUT/logs/qual.log")" -eq 2 ] && ! grep -q "QUAL FAIL" "$OUT/logs/qual.log"
