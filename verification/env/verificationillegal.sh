#!/bin/sh
# TEST-036: every illegal parameter set is rejected at elaboration and every legal one is accepted (REQ-PARAM-001).
# usage: verificationillegal.sh [rtl folder]
HERE=$(cd "$(dirname "$0")" && pwd)
RTL=${1:-$HERE/../../rtl}
VERILATOR=${VERILATOR:-verilator}
cd "$RTL" || exit 1
BAD=0; CNT=0
while read -r want set; do
  args=""; for p in $set; do args="$args -GPARA_I2S_$p"; done
  msg=$("$VERILATOR" --lint-only -Wno-lint -Wno-style -Wno-fatal --top-module m_vlsit_apb_i2s_top $args -f filelist.f 2>&1); rc=$?
  if echo "$msg" | grep -q "m_vlsit_i2s_illegal_"; then got=reject; elif [ $rc = 0 ]; then got=accept; else got=other-error; fi
  CNT=$((CNT+1)); if [ $got = $want ]; then r=PASS; else r=FAIL; BAD=$((BAD+1)); fi
  echo "$r expected $want, got $got: $set"
done <<'SETS'
reject TX_EN=0 RX_EN=0
reject TX_LINES=0
reject TX_LINES=5
reject RX_LINES=0
reject RX_LINES=5
reject FIFO_DEPTH=1
reject FIFO_DEPTH=12
reject FIFO_DEPTH=512
reject MAX_SLOTS=1
reject MAX_SLOTS=33
reject SYNC_DEPTH=1
reject SYNC_DEPTH=4
accept TX_EN=1
accept FIFO_DEPTH=2 MAX_SLOTS=2
accept FIFO_DEPTH=256 TX_LINES=4 RX_LINES=4 SYNC_DEPTH=3
accept TX_EN=0 TRI_EN=1
accept MASTER_EN=0 ONDEM_EN=1
accept LINE_EN=0 AUD_EN=0 LPBK_EN=0
SETS
echo "TEST-036 illegal builds: $CNT parameter sets, $BAD failed"
[ $BAD = 0 ]
