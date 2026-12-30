#!/usr/bin/env python3
"""Injected-bug (mutation) copies of the RTL for the testbench evidence (R-088).
  mutate.py make   : write verification/env/mutants/<id>/rtl (copy of the changed file with one injected bug and a filelist.f
                     with absolute paths); I2S_OUT selects another output folder
  mutate.py list   : print the table of injected bugs
The testbench then runs against each copy (verificationrun_mutants.sh); a bug is caught when the run fails or does not finish."""
import os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
V = os.path.dirname(HERE)
RTL = os.path.abspath(os.path.join(V, "..", "..", "rtl"))
OUT = os.path.join(os.environ.get("I2S_OUT") or V, "mutants")

# id, file, old text, new text, requirement the bug breaks
MUT = [
    ("M01", "m_vlsit_i2s_frame.sv", "LPARA_FMT_I2S[2:0]:    begin w_early = 1'b1;", "LPARA_FMT_I2S[2:0]:    begin w_early = 1'b0;", "REQ-FUNC-005 I2S frame sync one bit before the MSB"),
    ("M02", "m_vlsit_i2s_frame.sv", "LPARA_FMT_LJ[2:0]:     begin w_early = 1'b0;", "LPARA_FMT_LJ[2:0]:     begin w_early = 1'b1;", "REQ-FUNC-006 left-justified frame sync with the MSB"),
    ("M03", "m_vlsit_i2s_irq.sv", "assign o_sts = i_raw & i_en;", "assign o_sts = i_raw | i_en;", "REQ-IF-010 masked status is raw AND enable"),
    ("M04", "m_vlsit_i2s_rxdes.sv", "assign o_ovr   = reg_push & w_full_any;", "assign o_ovr   = 1'b0;", "REQ-FUNC-015 receive overrun cause"),
    ("M05", "m_vlsit_i2s_txser.sv", "assign o_und      = w_und;", "assign o_und      = 1'b0;", "REQ-FUNC-014 transmit underrun cause"),
    ("M06", "m_vlsit_i2s_txser.sv", "assign w_tri    = (PARA_I2S_TRI_EN != 32'd0) & i_tri;", "assign w_tri    = 1'b0;", "REQ-FUNC-020 masked slot releases the line with tri-state"),
    ("M07", "m_vlsit_i2s_frame.sv", "assign w_div_m1 = (reg_div == 16'd0) ? 16'd0 : (reg_div - 16'd1);", "assign w_div_m1 = reg_div;", "REQ-FUNC-017 bit clock half period equals the divider"),
    ("M08", "m_vlsit_i2s_dmahs.sv", "if (i_dma_en && i_wm_cond && !i_dma_ack)", "if (i_dma_en && i_wm_cond)", "REQ-FUNC-028 request not raised while acknowledged"),
    ("M09", "m_vlsit_i2s_regctl.sv", "(o_tx_level <= i_tx_wm)", "(o_tx_level < i_tx_wm)", "REQ-FUNC-016 transmit watermark at or below"),
    ("M10", "m_vlsit_i2s_regctl.sv", "(o_rx_level >= i_rx_wm)", "(o_rx_level > i_rx_wm)", "REQ-FUNC-016 receive watermark at or above"),
    ("M11", "m_vlsit_i2s_txser.sv", "assign w_half = i_nx_pack_hi ? w_src[LPARA_WORD_W-1 -: LPARA_HALF_W] : w_src[LPARA_HALF_W-1:0];",
     "assign w_half = i_nx_pack_hi ? w_src[LPARA_HALF_W-1:0] : w_src[LPARA_WORD_W-1 -: LPARA_HALF_W];", "REQ-FUNC-010 packing order of the halves"),
    ("M12", "m_vlsit_i2s_frame.sv", "assign o_align    = reg_align;", "assign o_align    = ~reg_align;", "REQ-FUNC-010 alignment of the sample in the word"),
    ("M13", "m_vlsit_i2s_frame.sv", "reg_ev_sync <= w_miss | w_unexp;", "reg_ev_sync <= w_miss;", "REQ-FUNC-022 frame sync inside a frame"),
    ("M14", "m_vlsit_i2s_frame.sv", "~reg_hung_lat & (reg_tmo_pre == 8'hFF) &\n                        ((reg_tmo_cnt", "~reg_hung_lat & (reg_tmo_pre == 8'h7F) &\n                        ((reg_tmo_cnt", "REQ-FUNC-023 timeout of 256 master clocks per unit"),
    ("M15", "m_vlsit_i2s_regctl.sv", "(i_tx_en | i_tx_busy_s | w_tx_hold)", "(i_tx_en | i_tx_busy_s)", "ASM-019 busy includes the pending flush"),
    ("M16", "m_vlsit_i2s_irq.sv", "assign o_irq_any = |o_sts;", "assign o_irq_any = |i_raw;", "REQ-IF-010 pin is the OR of the masked status"),
    ("M17", "m_vlsit_i2s_regctl.sv", "assign o_tx_full  = (o_tx_level >= ", "assign o_tx_full  = (o_tx_level > ", "REQ-FUNC-030 full flag of the transmit FIFO"),
    ("M18", "m_vlsit_i2s_frame.sv", "w_err_run = i_err & ~reg_auto & ", "w_err_run = i_err & ", "F-01, BUG-001 automatic restart keeps the clocks running"),
    ("M19", "m_vlsit_i2s_frame.sv", "w_admit ? (w_err_pend | (reg_auto & ~i_fifo_ok & (reg_rec | ~w_big))) : reg_skip", "w_admit ? w_err_pend : reg_skip", "F-01, BUG-008 frame without a full set of words is skipped as a whole"),
    ("M20", "m_vlsit_i2s_frame.sv", "assign o_starve  = w_admit & w_skip_c & ~reg_rec;", "assign o_starve  = 1'b0;", "F-01 cause set at the first skipped frame"),
    ("M21", "m_vlsit_i2s_txser.sv", "(~w_tri | (i_nx_active & i_nx_slot_en &", "(~w_tri | ~i_nx_active | (i_nx_slot_en &", "F-02, BUG-002 line released without a frame"),
    ("M22", "m_vlsit_i2s_txser.sv", "(i_nx_bit_vld | ~i_padz)", "1'b1", "F-02 line released in the padding"),
    ("M23", "m_vlsit_i2s_txfifo.sv", "({26'd0, i_words_pf} > PARA_I2S_FIFO_DEPTH) ?", "1'b0 ?", "BUG-003 ready threshold limited to the FIFO depth"),
    ("M24", "m_vlsit_i2s_rxfifo.sv", "({26'd0, i_words_pf} > PARA_I2S_FIFO_DEPTH) ? LPARA_PTR_W'(32'd1) :", "1'b0 ? LPARA_PTR_W'(32'd1) :", "BUG-003 room threshold limited to the FIFO depth"),
    ("M25", "m_vlsit_i2s_frame.sv", "(w_first_l ? i_mute : reg_mute)", "i_mute", "F-03 mute applies at a frame boundary"),
    ("M26", "m_vlsit_i2s_rxdes.sv", "((reg_sil_cnt + 16'd1) == i_sil)", "(reg_sil_cnt == i_sil)", "F-03 silence cause after exactly nfrm frames"),
    ("M27", "m_vlsit_i2s_frame.sv", "w_rep_nxt  = w_mono & w_seen_base;", "w_rep_nxt  = 1'b0;", "F-04 mono takes one word for a frame"),
    ("M28", "m_vlsit_i2s_frame.sv", "w_mono ? {5'd0, (w_en_cnt != 6'd0)} :", "w_mono ? w_en_cnt :", "F-04 mono frame needs one word in the FIFO"),
    ("M29", "m_vlsit_i2s_rxdes.sv", "w_sign_idx = i_data_w[4:0] - 5'd1;", "w_sign_idx = i_data_w[4:0] - 5'd2;", "F-05 sign bit of the sample"),
    ("M30", "m_vlsit_i2s_regctl.sv", "reg_tx_line_req <= w_tx_line_ev |", "reg_tx_line_req <= 1'b0 |", "F-06 write of the line register flushes the FIFO"),
    ("M31", "m_vlsit_i2s_regctl.sv", "LPARA_LVL_W'(o_tx_nline * PARA_I2S_FIFO_DEPTH)", "LPARA_LVL_W'(PARA_I2S_TX_LINES * PARA_I2S_FIFO_DEPTH)", "F-06 full flag counts the enabled lines"),
    ("M32", "m_vlsit_i2s_txser.sv", "i_line[gen_line_idx] & w_cur[LPARA_WORD_W-1]", "w_cur[LPARA_WORD_W-1]", "F-06 disabled line sends zeros"),
    ("M33", "m_vlsit_i2s_frame.sv", "reg_bclk_oe <= w_master & ~o_lpbk &", "reg_bclk_oe <= w_master &", "F-07 bit clock pin released in loopback"),
    ("M34", "m_vlsit_i2s_rxdes.sv", "i_lpbk ? reg_lpbk_pipe[PARA_I2S_SYNC_DEPTH-1]", "i_lpbk ? reg_lpbk_pipe[0]", "F-07 loopback delay equals the clock delay"),
    ("M35", "m_vlsit_i2s_frame.sv", "(!w_grp_wait || i_grp_rdy)", "1'b1", "F-08 grouped units start together"),
    ("M36", "m_vlsit_i2s_irq.sv", "32'h0E7", "32'h0FF", "F-09 receive causes stay off the transmit output"),
    ("M37", "m_vlsit_i2s_irq.sv", "i_ev_rx[4] | i_ev_tx[4]", "1'b0", "F-03 silence cause reaches the raw status"),
    ("M38", "m_vlsit_i2s_frame.sv", "(reg_auto & ~i_fifo_ok & (reg_rec | ~w_big))", "(reg_auto & ~i_fifo_ok)", "F-01 steady stream with a frame larger than the FIFO"),
    ("M39", "m_vlsit_i2s_cfgsync.sv", "& ~w_snap_ack & ~o_busy;", "& ~w_snap_ack;", "REQ-FUNC-002 a snapshot is sent only to a stopped unit (BUG-010)"),
    ("M40", "m_vlsit_i2s_cfgsync.sv", ".i_d         (reg_en_req),", ".i_d         (i_en),", "REQ-FUNC-002 the engine sees a short disable (BUG-010)"),
    ("M41", "m_vlsit_i2s_cfgsync.sv", ".i_ack       (reg_snap_taken),", ".i_ack       (w_snap_ack_dst),", "REQ-FUNC-002 no idle handshake before busy (BUG-010)"),
    ("M42", "m_vlsit_i2s_frame.sv", "assign w_commit_run = w_master & w_early & reg_commit;", "assign w_commit_run = 1'b0;", "REQ-FUNC-027 every frame sync has its frame (BUG-011)"),
    ("M43", "m_vlsit_i2s_frame.sv", "i_en & w_ready_ok & ~w_err_pend;", "i_en & w_ready_ok;", "REQ-FUNC-014 no frame sync after the frame with the error (BUG-012)"),
    ("M44", "m_vlsit_i2s_frame.sv", "(w_err_pend | (reg_auto & ~i_fifo_ok", "((reg_auto & ~i_fifo_ok", "REQ-FUNC-015 an announced frame stores nothing after an overrun (BUG-012)"),
    ("M45", "m_vlsit_i2s_frame.sv", "w_err_pend ? ENUM_ST_ERR : ENUM_ST_ARM", "ENUM_ST_ARM", "REQ-FUNC-014 error state at the end of the frame (BUG-012)"),
    ("M46", "m_vlsit_i2s_frame.sv", "          w_cfg_load    = 1'b1;\n          w_rec_nxt     = 1'b0;", "          w_cfg_load    = 1'b1;", "REQ-FUNC-026 new start after a disable with a pending error (BUG-012)"),
    ("M47", "m_vlsit_i2s_txfifo.sv", "w_level_push = reg_wcnt_inc - reg_pop_words;", "w_level_push = reg_wcnt - reg_pop_words;", "REQ-FUNC-016 the transmit level contains the write of the same cycle (DEC-033)"),
    ("M48", "m_vlsit_i2s_rxfifo.sv", "w_level_pop  = reg_push_words - reg_rcnt_inc;", "w_level_pop  = reg_push_words - reg_rcnt;", "REQ-FUNC-016 the receive level contains the read of the same cycle (DEC-033)"),
    ("M49", "m_vlsit_i2s_rxfifo.sv", "reg_level[LPARA_LEV_W-1] ? '0 : LPARA_CNT_W'(reg_level)", "LPARA_CNT_W'(reg_level)", "REQ-FUNC-016 no level below 0 (DEC-033)"),
    ("M50", "m_vlsit_apb_i2s_top.sv", "    .i_rst_n_src (i_rst_n_apb),\n    .i_scan_mode (i_dft_scan_mode),", "    .i_rst_n_src (i_rst_n_apb),\n    .i_scan_mode (1'b0),", "REQ-DFT-002 APB reset controllable in scan mode"),
    ("M51", "m_vlsit_apb_i2s_top.sv", "    .i_rst_n_src (i_rst_n_mclk),\n    .i_scan_mode (i_dft_scan_mode),", "    .i_rst_n_src (i_rst_n_mclk),\n    .i_scan_mode (1'b0),", "REQ-DFT-002 master reset controllable in scan mode"),
    ("M52", "m_vlsit_i2s_frame.sv", "reg_ws_lvl_d <= w_ws_act_lvl | (reg_fsm_frame_current_state == ENUM_ST_OFF);", "reg_ws_lvl_d <= w_ws_act_lvl;", "BUG-013 E1: a new configuration is no frame sync edge"),
    ("M53", "m_vlsit_i2s_frame.sv", "reg_ws_pipe    <= (reg_fsm_frame_current_state == ENUM_ST_ARM) ? {LPARA_PIPE_W{~w_ws_lvl_act}} :", "reg_ws_pipe    <= 1'b0 ? {LPARA_PIPE_W{~w_ws_lvl_act}} :", "BUG-013 E2: no old value in the frame sync delay"),
    ("M54", "m_vlsit_i2s_frame.sv", "(reg_fsm_frame_current_state == ENUM_ST_ARM) ? ~w_ws_lvl_act :\n                      reg_ws_pipe", "1'b0 ? ~w_ws_lvl_act :\n                      reg_ws_pipe", "BUG-013 E3: inactive level for the other unit in ARM"),
    ("M55", "m_vlsit_i2s_rxfifo.sv", "reg_rd_en <= i_rd_en & ~o_rd_empty;", "reg_rd_en <= i_rd_en;", "DEC-035: only an accepted read takes a word"),
    ("M56", "m_vlsit_i2s_rxfifo.sv", "      w_level_nxt = w_level_pop;", "      w_level_nxt = w_level_keep;", "DEC-035: the pop of this cycle is in the receive level"),
    ("M57", "m_vlsit_i2s_regctl.sv", "(o_rx_level == '0) | (reg_rx_pop & (o_rx_level == LPARA_LVL_W'(1'b1)))", "(o_rx_level == '0)", "DEC-035: a pending pop counts for the empty flag"),
    ("M58", "m_vlsit_i2s_regctl.sv", "(reg_rx_pop ? ((o_rx_level > i_rx_wm)", "(1'b0 ? ((o_rx_level > i_rx_wm)", "DEC-035: a pending pop counts for the receive watermark"),
    ("M59", "m_vlsit_i2s_txfifo.sv", "      w_level_nxt = w_level_push;", "      w_level_nxt = w_level_keep;", "DEC-035: the write of this cycle is in the transmit level"),
    ("M60", "m_vlsit_i2s_regctl.sv", "reg_rx_line_sel <= w_rx_line_sel;", "reg_rx_line_sel <= reg_rx_pop ? w_rx_line_sel : reg_rx_line_sel;", "DEC-035: the line selection follows a write of the line register"),
    ("M61", "m_vlsit_i2s_frame.sv", "(w_ws_edge & (w_src_bclk == reg_bpol))", "(w_ws_edge & w_tick_l)", "BUG-014 E1: a frame sync edge after the launch edge starts the unit"),
    ("M62", "m_vlsit_i2s_frame.sv", "else if (w_ws_edge && (w_src_bclk != reg_bpol))", "else if (1'b0)", "BUG-014 E2: a frame sync edge before the launch edge is held"),
    ("M63", "m_vlsit_i2s_dmahs.sv", "else if (!i_dma_en)", "else if (!i_dma_en || !i_wm_cond)", "REQ-FUNC-028 request kept until the acknowledge although the level changes"),
    ("M64", "m_vlsit_i2s_dmahs.sv", "else if (!i_dma_en)", "else if (1'b0)", "REQ-FUNC-028 request falls when the DMA is disabled"),
    ("M65", "m_vlsit_i2s_dmahs.sv", "ENUM_ST_WAIT: begin\n        if (!i_dma_ack)\n          w_fsm_dmahs_nxt_state = ENUM_ST_IDLE;", "ENUM_ST_WAIT: begin\n        if (!i_dma_ack)\n          w_fsm_dmahs_nxt_state = i_dma_en ? ENUM_ST_REQ : ENUM_ST_IDLE;", "REQ-FUNC-028 no new request without the condition"),
    ("M66", "m_vlsit_i2s_dmahs.sv", "i_dma_en & i_one_cond & ~i_dma_ack;", "i_dma_en & i_one_cond;", "REQ-FUNC-029 single low while the acknowledge is high"),
    ("M67", "csr/m_vlsit_csr_i2s.sv", "assign w_i2s_irq_raw_frm_nxt = (i_hw_we_i2s_irq_raw_frm) ?", "assign w_i2s_irq_raw_frm_nxt = (i_hw_we_i2s_irq_raw_frm & ~w_we_i2s_irq_raw) ?", "Section 11.4 hardware set wins over a software clear"),
    ("M68", "m_vlsit_i2s_irq.sv", "assign w_inj_rise = i_inj & ~reg_inj_d;", "assign w_inj_rise = i_inj;", "REQ-IF-010 injection on the rising edge only"),
    ("M69", "m_vlsit_i2s_irq.sv", "(i_frm_sel ? i_ev_rx[3] : i_ev_tx[3])", "(i_frm_sel ? i_ev_tx[3] : i_ev_tx[3])", "REQ-FUNC-024 frame-done of the selected unit"),
    ("M70", "m_vlsit_i2s_irq.sv", "32'h1F8", "32'h178", "REQ-IF-013 frame-done drives the receive output too"),
    ("M71", "m_vlsit_apb_i2s_top.sv", ".i_i2s_cap_tri                 (LPARA_CAP_TRI[0]),", ".i_i2s_cap_tri                 (1'b0),", "REQ-REG-005 capability bit"),
    ("M72", "csr/m_vlsit_csr_i2s.sv", "= {8{reg_wstrb[gen_lane]}};", "= {8{1'b1}};", "Section 11.4 byte lanes with i_slverr_en = 0"),
    ("M73", "m_vlsit_i2s_regctl.sv", "reg_rx_line_req <= w_rx_line_ev |", "reg_rx_line_req <= 1'b0 |", "REQ-FUNC-038 line write empties the receive FIFO"),
    ("M74", "m_vlsit_apb_i2s_top.sv", ".i_hw_we_i2s_tx_sts_sync       (w_tx_flag_we[0]),", ".i_hw_we_i2s_tx_sts_sync       (w_rx_flag_we[0]),", "REQ-FUNC-022 sync flag of the right unit"),
    ("M75", "m_vlsit_i2s_frame.sv", "(reg_auto | w_master | (reg_fsm_frame_current_state == ENUM_ST_STOP)) & i_err", "(reg_auto | w_master) & i_err", "REQ-FUNC-014, 015 zeros and no store after an error while the unit stops (BUG-019)"),
    ("M76", "m_vlsit_i2s_rxfifo.sv", "w_rcnt_nxt     = reg_push_words;", "w_rcnt_nxt     = '0;", "DEC-007 receive level after the global soft reset that follows a reset of the APB domain alone (BUG-024)"),
]


def absolute_filelist(dst_dir):
    out = []
    for line in open(os.path.join(RTL, "filelist.f"), encoding="utf-8"):
        t = line.strip()
        if not t or t.startswith(("//", "#")): continue
        src = os.path.normpath(os.path.join(RTL, t))
        mut = os.path.join(dst_dir, t)
        out.append((mut if os.path.exists(mut) else src).replace("\\", "/"))
    return out


def make():
    shutil.rmtree(OUT, ignore_errors=True)
    for mid, fname, old, new, req in MUT:
        d = os.path.join(OUT, mid, "rtl")
        os.makedirs(os.path.dirname(os.path.join(d, fname)))
        shutil.copy(os.path.join(RTL, fname), os.path.join(d, fname))
        p = os.path.join(d, fname)
        s = open(p, encoding="utf-8", newline="").read()
        if "\r\n" in s: old, new = old.replace("\n", "\r\n"), new.replace("\n", "\r\n")
        if s.count(old) != 1:
            print(mid, "ERROR: pattern found %d times in %s" % (s.count(old), fname)); continue
        open(p, "w", encoding="utf-8", newline="").write(s.replace(old, new))
        with open(os.path.join(d, "filelist.f"), "w") as f:
            for l in absolute_filelist(d): f.write(l + "\n")
        print(mid, "ok", fname)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "list":
        for m in MUT: print("| %s | %s | %s |" % (m[0], m[1], m[4]))
    else:
        make()
