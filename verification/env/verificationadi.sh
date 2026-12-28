#!/bin/sh
# Converts the I2S controller of Analog Devices (axi_i2s_adi, VHDL) to Verilog for TEST-058, and checks the conversion.
# The VHDL files are NOT part of this repository (GPL-2.0 or ADI BSD). Get the five files of the folder
# library/axi_i2s_adi, commit c4c1fdc062e73d73cc574c96863566941c3c0981, from github.com/analogdevicesinc/hdl:
#   fifo_synchronizer.vhd i2s_clkgen.vhd i2s_controller.vhd i2s_rx.vhd i2s_tx.vhd
# usage: verificationadi.sh           result: $I2S_OUT/adi/adi_i2s_24.v (set ADI_I2S_V to this file for verificationbuild.sh)
# Environment: ADI_I2S_DIR folder of the five files; I2S_OUT output folder; GHDL command of GHDL 4.1 or later
# The files are used unmodified; the script stops when a hash is different from verification/docs/model_register.json.
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${I2S_OUT:-$HERE}/adi
G=${GHDL:-ghdl}
[ -d "$ADI_I2S_DIR" ] || { echo "SKIPPED: ADI_I2S_DIR is not set or not a folder"; exit 3; }
command -v "$G" > /dev/null 2>&1 || { echo "SKIPPED: GHDL not found"; exit 3; }
mkdir -p "$OUT"; cd "$OUT" || exit 1
for f in fifo_synchronizer i2s_clkgen i2s_tx i2s_rx i2s_controller; do
  h=$(sha256sum "$ADI_I2S_DIR/$f.vhd" | cut -d' ' -f1)
  grep -q "$h" "$HERE/../docs/model_register.json" || { echo "hash of $f.vhd is not in the model register"; exit 1; }
  "$G" -a --std=93c -fsynopsys --workdir=. "$ADI_I2S_DIR/$f.vhd" || exit 1
done
"$G" --synth --std=93c -fsynopsys --workdir=. --out=verilog i2s_controller > ctrl.v 2> synth.log || { cat synth.log; exit 1; }
# the top module gets its own name; nothing else is changed
sed 's/^module i2s_controller\b/module adi_i2s_24/' ctrl.v > adi_i2s_24.v
grep -q "^module adi_i2s_24" adi_i2s_24.v && echo "converted: $OUT/adi_i2s_24.v"
