#!/bin/sh
# Waveform evidence: builds the synthesis-branch design with VCD tracing, runs the 21 scenarios of section 10.3
# (one VCD per scenario), then compares every figure with its simulated window (legacy_tools/wf_figures.py --check).
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${I2S_OUT:-$HERE}
PY=${PY:-python3}
sh "$HERE/verificationbuild.sh" wf --syn --wave +define+GRP_SEL +define+GRP_W || exit 1
mkdir -p "$OUT/waveforms_sim" "$OUT/logs/wf"
i=0
for st in wf_001_apb_rw wf_002_apb_error wf_003_i2s_tx_master wf_004_i2s_rx_slave wf_005_fmt_i2s_lj wf_006_pcm_tdm_mask \
          wf_007_mask_change wf_008_unit_start wf_009_tx_underrun_auto wf_010_rx_overrun_err wf_011_ondemand wf_012_sync_hung \
          wf_013_dma_burst wf_014_dma_single wf_015_irq_four wf_016_stop_flush wf_017_reset \
          wf_018_mute wf_019_loopback wf_020_group_start wf_021_line_write; do
  i=$((i+1))
  "$OUT/build/wf/Vtb_i2s" +WF=$i +VCD="$OUT/waveforms_sim/$st.vcd" > "$OUT/logs/wf/$st.log" 2>&1
  echo "$st: $(grep -E '^assertion failures' "$OUT/logs/wf/$st.log")"
done
"$PY" "$HERE/legacy_tools/wf_figures.py" --check
