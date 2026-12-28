// =====================================================================================
// Group N: start of a unit (BUG-013). The expected values come from the serial device model i2s_dev, which is
// written from the specification and REF-006; no signal inside the design is read.
// =====================================================================================
// Activation edges of the frame sync that the two device models drive (model as master)
time ws_t [0:1][$];
always @(dev_tx_ws) if (dtx.master && dtx.run && dev_tx_ws === dtx.lvl_act()) ws_t[0].push_back($time);
always @(dev_rx_ws) if (drx.master && drx.run && dev_rx_ws === drx.lvl_act()) ws_t[1].push_back($time);

// frame of the first activation edge at or after a time; -1 when there is none
function automatic int frame_after(input int u, input time t);
  for (int i = 0; i < ws_t[u].size(); i++) if (ws_t[u][i] >= t) return i;
  return -1;
endfunction

/* ---------------------------------------------------------------------------------------
TEST-050  Slave enabled at every place of a running frame
Priority            : 1 (BUG-013: wrong samples in a normal use, enable while the bus runs)
Purpose             : a slave starts only with an activation edge that occurs after its configuration is loaded
Requirements        : REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-004 to REQ-FUNC-008, REQ-FUNC-022, state ENUM_ST_ARM, OP-001, OP-002
Configuration       : every build; formats 0 to 5 (format 1 only without PARA_I2S_FMT_EXT_EN), both clock polarities,
                      2 slots of 8 bits, bit clock = master clock / 12; after reset, and after a run with a format
                      whose frame sync has the opposite active level
Software flow       : 1 reset; 2 (second form) configure the old format, enable, disable, poll busy, flush;
                      3 write frame, sync, clock, mask, FIFO registers; 4 write the transmit words; 5 clear the causes;
                      6 set the enable bits; 7 read status, causes and receive words
Stimulus            : the model runs both buses as master from the beginning; the enable is written at 24 places of the
                      frame (8 in the second form); transmit words 1, 2, ...; receive words 1, 2, ... from the model
Checks (each summed over the places, failure = one or more wrong places; deadline 7 frames after the enable)
  N50-1 receive: K whole frames arrive                                (REQ-FUNC-001, OP-002)
  N50-2 receive: the first word is slot 0, line 0 of a frame          (REQ-FUNC-004 to 008)
  N50-3 receive: the words follow in the order of the model           (REQ-FUNC-003, REQ-FUNC-012)
  N50-4 receive: the first frame begins after the enable, not later than the first edge that is seen (ENUM_ST_ARM)
  N50-5 transmit: the first word is in slot 0, line 0                 (REQ-FUNC-004 to 008)
  N50-6 transmit: the words follow in the order of the FIFO           (REQ-FUNC-003, REQ-FUNC-012)
  N50-7 transmit: the first frame begins after the enable, not later than the first edge that is seen (ENUM_ST_ARM)
  N50-8 no sync error cause                                           (REQ-FUNC-022)
  N50-9 both units are busy after the enable                          (OP-001)
Expected end state  : both units run aligned to the frames of the model
Defect targeted     : BUG-013 cause A; injected bug M52
Oracle              : i2s_dev as master, source and capture; qualified by tb_i2s_dev_qual.sv
Replay              : verificationbuild.sh n --group=N ; Vtb_i2s +TEST=T050 +SEED=1
Waveform            : +TEST=T050 +SHORT +VCD=<file> runs one place (format 4, frame sync active); see verificationREADME.md
--------------------------------------------------------------------------------------- */
task automatic t_start_slave();
  localparam int HP = 6;
  int  fr, k_fr, nw, w, place, f_lo, f_hi, j, n_case; int c [1:9]; bit ok; time t0, t1; logic [31:0] v, st;
  bit  low, sh;
  begin
    begin_test("TEST-050 slave enabled inside a running frame", "BUG-013 REQ-FUNC-001 REQ-FUNC-004..008 REQ-FUNC-022");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); fr = 16 * 2 * HP; k_fr = (DEPTH / 2 < 3) ? DEPTH / 2 : 3; nw = k_fr * 2 * LINES;
    for (int f = 0; f < 6; f++) for (int bp = 0; bp < 2; bp++) for (int p = 0; p < 2; p++)
      if ((FMT_EXT_EN != 0 || (f == 1 && p == 0)) && (!sh || (f == 4 && bp == 0 && p == 0))) begin
        for (int i = 1; i <= 9; i++) c[i] = 0;
        n_case = 0; low = !(f >= 3);                                      // format 0 is used with an active-low frame sync
        for (int d = 0; d < ((p == 0) ? 24 : 8); d++) if (!sh || d == 6) begin
          place = (p == 0) ? d * 8 + d % 5 : d * 24 + d % 7;
          feat_reset(!low); n_case++;
          dev_cfg(0, f, 2, 8, 8, bp, 3, 1, 0, 32'hFFFFFFFF); dev_cfg(1, f, 2, 8, 8, bp, 3, 1, 0, 32'hFFFFFFFF);
          dtx.hp_ps = HP * TM_PS; drx.hp_ps = HP * TM_PS; dtx.cap_en = 1; drx.src_en = 1;
          for (int i = 1; i <= 250; i++) drx.src_q.push_back(i);
          dtx.master = 1; drx.master = 1; dtx.run = 1; drx.run = 1; wait_m(1); ws_t[0].delete(); ws_t[1].delete();
          if (p == 1) begin                                               // the old configuration has the opposite active level
            for (int u = 0; u < 2; u++) if ((u == 0) ? TX_EN != 0 : RX_EN != 0) begin
              cfg_unit(u, low ? 4 : 1, 2, 8, 8, 0, 0, 32'hFFFFFFFF, 2, bp, 1, 0, 1, 1);
              unit_en(u, 1 << C_AUTO);
            end
            wait_m(fr);
            for (int u = 0; u < 2; u++) if ((u == 0) ? TX_EN != 0 : RX_EN != 0) begin unit_dis(u); flush_unit(u); end
          end
          for (int u = 0; u < 2; u++) if ((u == 0) ? TX_EN != 0 : RX_EN != 0)
            cfg_unit(u, f, 2, 8, 8, 0, 0, 32'hFFFFFFFF, 2, bp, 3, 1, 0, 1);
          if (TX_EN != 0) for (int i = 1; i <= nw; i++) wr32(U(0, R_DATA), i);
          wait_m(120 + place); wr32(R_IRAW, 32'hFFFF);
          t0 = $time;
          if (TX_EN != 0) unit_en(0, 1 << C_AUTO);
          if (RX_EN != 0) unit_en(1, 1 << C_AUTO);
          wait_m(40); t1 = $time; ok = 1;
          if (TX_EN != 0) begin rd32(U(0, R_STS), st); ok &= st[0]; end
          if (RX_EN != 0) begin rd32(U(1, R_STS), st); ok &= st[0]; end
          if (!ok) c[9]++;
          wait_m((k_fr + 4) * fr);
          rd32(R_IRAW, v); if (v[I_SYNC]) c[8]++;
          if (RX_EN != 0) begin
            rd32(U(1, R_STS), st); if (st[27:16] < nw) c[1]++;
            f_lo = frame_after(1, t0); f_hi = frame_after(1, t1);
            rd32(U(1, R_DATA), v); w = v;
            if (w < 1 || (w - 1) % (2 * LINES) != 0) c[2]++;
            if (w < 1 || (w - 1) / (2 * LINES) < f_lo || (w - 1) / (2 * LINES) > f_hi) c[4]++;
            ok = 1; for (int i = 1; i < nw; i++) begin rd32(U(1, R_DATA), v); if (v !== w + i) ok = 0; end
            if (!ok) c[3]++;
          end
          if (TX_EN != 0) begin
            f_lo = frame_after(0, t0); f_hi = frame_after(0, t1);
            j = 0; while (j < dtx.cap_val.size() && dtx.cap_val[j] === 32'h0) j++;
            if (j + nw > dtx.cap_val.size()) begin c[5]++; c[6]++; c[7]++; end
            else begin
              if (dtx.cap_val[j] !== 32'h1 || dtx.cap_slot[j] != 0 || dtx.cap_line[j] != 0) c[5]++;
              if (dtx.cap_frame[j] < f_lo || dtx.cap_frame[j] > f_hi) c[7]++;
              ok = 1; for (int i = 0; i < nw; i++) if (dtx.cap_val[j + i] !== i + 1) ok = 0;
              if (!ok) c[6]++;
            end
          end
          dtx.run = 0; drx.run = 0; wait_m(2 * HP + 2);
        end
        if (RX_EN != 0) begin
          check(c[1] == 0, $sformatf("N50-1 fmt %0d bpol %0d p%0d receive: frames missing at %0d of %0d places", f, bp, p, c[1], n_case));
          check(c[2] == 0, $sformatf("N50-2 fmt %0d bpol %0d p%0d receive: first word is not slot 0 at %0d of %0d places", f, bp, p, c[2], n_case));
          check(c[3] == 0, $sformatf("N50-3 fmt %0d bpol %0d p%0d receive: word order wrong at %0d of %0d places", f, bp, p, c[3], n_case));
          check(c[4] == 0, $sformatf("N50-4 fmt %0d bpol %0d p%0d receive: first frame wrong at %0d of %0d places", f, bp, p, c[4], n_case));
        end
        if (TX_EN != 0) begin
          check(c[5] == 0, $sformatf("N50-5 fmt %0d bpol %0d p%0d transmit: first word not in slot 0 at %0d of %0d places", f, bp, p, c[5], n_case));
          check(c[6] == 0, $sformatf("N50-6 fmt %0d bpol %0d p%0d transmit: word order wrong at %0d of %0d places", f, bp, p, c[6], n_case));
          check(c[7] == 0, $sformatf("N50-7 fmt %0d bpol %0d p%0d transmit: first frame wrong at %0d of %0d places", f, bp, p, c[7], n_case));
        end
        check(c[8] == 0, $sformatf("N50-8 fmt %0d bpol %0d p%0d: sync error at %0d of %0d places", f, bp, p, c[8], n_case));
        check(c[9] == 0, $sformatf("N50-9 fmt %0d bpol %0d p%0d: not busy at %0d of %0d places", f, bp, p, c[9], n_case));
      end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-051  Start of two units on a shared clock, with any level on the unused pins
Priority            : 2 (BUG-013: every word wrong when the unused pins are high)
Purpose             : a unit on the clock of the other unit starts with the first frame of that unit; the pins that it
                      does not use have no effect
Requirements        : REQ-FUNC-012, REQ-FUNC-018, REQ-FUNC-019, REQ-FUNC-022, F-08 (group start), OP-001
Configuration       : builds with both units and PARA_I2S_MASTER_EN = 1; formats 0 to 5 (format 1 only without
                      PARA_I2S_FMT_EXT_EN), both clock polarities, 2 slots of 8 bits, divider 5
Software flow       : 1 reset; 2 configure both units; 3 write the transmit words; 4 enable the unit on the shared
                      clock; 5 after 3 or 60 cycles enable the clock master (mode 2: both with the group bit);
                      6 read causes, level and receive words
Stimulus            : mode 0 receiver on the transmitter clock, mode 1 transmitter on the receiver clock, mode 2 as mode 0
                      with a group start; bit clock and frame sync input pins at all four levels
Checks (each summed over the levels and gaps; deadline K + 4 frames after the second enable)
  N51-1 the receiver holds the words of the model from its first frame on, in order (REQ-FUNC-012, REQ-FUNC-019)
  N51-2 the model captures the transmit words in order                (REQ-FUNC-012, REQ-FUNC-019)
  N51-3 the first word is in the first frame and every frame has its words (REQ-FUNC-001)
  N51-4 no sync error cause                                           (REQ-FUNC-022)
  N51-5 no word and no frame sync before the clock master is enabled  (REQ-FUNC-019, ENUM_ST_ARM)
  N51-6 a global soft reset at any place of a running frame, divider 1, gives no sync error (REQ-FUNC-025, REQ-FUNC-022):
        the divider keeps running, so the clock master can leave the state ARM after one cycle. One case is allowed
        (ASM-028, BUG-015): the reset reached the slave in an earlier cycle than the clock master. The two reset events in
        the IP show it; the cause is then cleared, and no new one may come. The number of these cases is printed
  N51-7 both units are busy after this reset                          (REQ-FUNC-025: the enable bits are kept)
  N51-8 with internal loopback, two frames of words written after this reset are received in order, bit-exact and from
        slot 0 on: a start on an old frame sync level is one bit early, and N51-6 does not see a shift of one bit
  N51-9 the sequence of step S14 (disable the slave, then the clock master, soft reset, enable again) gives no sync error
        at any of 10 places, without an exception, and both units run again (REQ-FUNC-025, REQ-FUNC-022)
Expected end state  : both units have moved K whole frames; after the soft reset both run again
Defect targeted     : BUG-013 causes A and B; injected bugs M52, M53 (needs PARA_I2S_SYNC_DEPTH = 3), M54
Oracle              : i2s_dev as source and capture on the pins of the clock master; qualified by tb_i2s_dev_qual.sv
Not covered         : divider 1 with an inverted clock and an active-low frame sync (BUG-009): the model is an external
                      receiver there and cannot see the first edge. TEST-033 covers this setting inside the IP.
Replay              : verificationbuild.sh n --group=N ; Vtb_i2s +TEST=T051 +SEED=1
Waveform            : +TEST=T051 +SHORT +VCD=<file> runs one case (format 1, mode 0, both pins high)
--------------------------------------------------------------------------------------- */
// master clock cycle in which the last soft reset event reached each unit (N51-6)
longint csrst [0:1] = '{0, 0};
generate
  if (TX_EN != 0) begin : g_srst_tx always @(posedge clk_mclk) if (dut.gen_tx.u_cfgsync_tx.o_srst_ev) csrst[0] <= mcyc; end
  if (RX_EN != 0) begin : g_srst_rx always @(posedge clk_mclk) if (dut.gen_rx.u_cfgsync_rx.o_srst_ev) csrst[1] <= mcyc; end
endgenerate
task automatic t_start_shared();
  localparam int DV = 5;
  int  fr, k_fr, nw, n_case, z, n_skew; int c [1:5]; bit ok, low, sh; logic [31:0] v, st, rx [$];
  begin
    begin_test("TEST-051 start on a shared clock", "BUG-013 REQ-FUNC-012 REQ-FUNC-019 REQ-FUNC-022");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); fr = 16 * 2 * DV; k_fr = (DEPTH / 2 < 3) ? DEPTH / 2 : 3; nw = k_fr * 2 * LINES;
    if (TX_EN != 0 && RX_EN != 0 && MASTER_EN != 0)
      for (int f = 0; f < 6; f++) for (int bp = 0; bp < 2; bp++) for (int m = 0; m < 3; m++)
        if ((FMT_EXT_EN != 0 || f == 1) && (!sh || (f == 1 && bp == 0 && m == 0))) begin
          for (int i = 1; i <= 5; i++) c[i] = 0;
          n_case = 0; low = !(f >= 3);
          for (int lv = 0; lv < 4; lv++) for (int g = 0; g < 2; g++) if (!sh || (lv == 3 && g == 1)) begin
            feat_reset(!low); n_case++; tx_follow_rx = (m == 1); rx_follow_tx = (m != 1);
            dev_cfg(0, f, 2, 8, 8, bp, 3, 1, 0, 32'hFFFFFFFF); dev_cfg(1, f, 2, 8, 8, bp, 3, 1, 0, 32'hFFFFFFFF);
            dtx.master = 0; drx.master = 0; dtx.div = DV; drx.div = DV; dtx.cap_en = 1; drx.src_en = 1;
            dtx.bclk_out = lv[1]; dtx.ws_out = lv[0]; drx.bclk_out = lv[1]; drx.ws_out = lv[0]; wait_m(10);
            for (int i = 0; i < 4 * nw; i++) begin samp[i] = 1 + rnd32() % 255; drx.src_q.push_back(samp[i]); end
            cfg_unit(0, f, 2, 8, 8, 0, 0, 32'hFFFFFFFF, DV, bp, 3, 1, 0, 1); cfg_unit(1, f, 2, 8, 8, 0, 0, 32'hFFFFFFFF, DV, bp, 3, 1, 0, 1);
            for (int i = 0; i < nw; i++) begin words[i] = 1 + rnd32() % 255; wr32(U(0, R_DATA), words[i]); end
            dtx.run = 1; drx.run = 1;
            if (m == 1) unit_en(0, 1 << C_SHR); else unit_en(1, (1 << C_SHR) | ((m == 2) ? 1 << C_GRP : 0));
            wait_m((g == 0) ? 3 : 60);
            if (g == 1) begin rd32(U(1, R_STS), st); if (st[27:16] != 0 || dtx.ws_edges != 0 || drx.ws_edges != 0) c[5]++; end
            if (m == 1) unit_en(1, 1 << C_ROLE); else unit_en(0, (1 << C_ROLE) | ((m == 2) ? 1 << C_GRP : 0));
            wait_m((k_fr + 1) * fr);
            rd32(R_IRAW, v); if (v[I_SYNC]) c[4]++;
            wait_m(3 * fr);
            rd32(U(1, R_STS), st); ok = (st[27:16] >= nw);
            for (int i = 0; i < nw; i++) begin rd32(U(1, R_DATA), v); if (v !== samp[i]) ok = 0; end
            if (!ok) c[1]++;
            if (dtx.cap_val.size() < nw) begin c[2]++; c[3]++; end
            else begin
              ok = 1; for (int i = 0; i < nw; i++) if (dtx.cap_val[i] !== words[i]) ok = 0;
              if (!ok) c[2]++;
              ok = 1; for (int i = 0; i < nw; i++) if (dtx.cap_frame[i] != i / (2 * LINES) || dtx.cap_slot[i] != (i / LINES) % 2) ok = 0;
              if (!ok) c[3]++;
            end
            dtx.run = 0; drx.run = 0; tx_follow_rx = 0; rx_follow_tx = 0;
          end
          check(c[1] == 0, $sformatf("N51-1 fmt %0d bpol %0d mode %0d: received words wrong in %0d of %0d cases", f, bp, m, c[1], n_case));
          check(c[2] == 0, $sformatf("N51-2 fmt %0d bpol %0d mode %0d: transmitted words wrong in %0d of %0d cases", f, bp, m, c[2], n_case));
          check(c[3] == 0, $sformatf("N51-3 fmt %0d bpol %0d mode %0d: words in a wrong frame or slot in %0d of %0d cases", f, bp, m, c[3], n_case));
          check(c[4] == 0, $sformatf("N51-4 fmt %0d bpol %0d mode %0d: sync error in %0d of %0d cases", f, bp, m, c[4], n_case));
          check(c[5] == 0, $sformatf("N51-5 fmt %0d bpol %0d mode %0d: activity before the start in %0d cases", f, bp, m, c[5]));
        end
    // global soft reset inside a frame: 40 places, both units run on the clock of the transmitter
    if (TX_EN != 0 && RX_EN != 0 && MASTER_EN != 0 && !sh)
      for (int f = 0; f < 6; f++) for (int bp = 0; bp < 2; bp++) if (FMT_EXT_EN != 0 || f == 1) begin
        c[1] = 0; c[2] = 0; c[3] = 0; c[4] = 0; n_skew = 0;
        for (int d = 0; d < 40; d++) begin
          feat_reset(0); dtx.master = 0; drx.master = 0;
          for (int u = 0; u < 2; u++) cfg_unit(u, f, 2, 8, 8, 0, 0, 32'hFFFFFFFF, 1, bp, 3, 1, 0, 1);
          if (LPBK_EN != 0) wr32(R_GCTRL, 32'h100);
          unit_en(1, (1 << C_SHR) | (1 << C_AUTO)); wait_m(20); unit_en(0, (1 << C_ROLE) | (1 << C_AUTO));
          wait_m(100 + d); wr32(R_IRAW, 32'hFFFF);
          wr32(R_GCTRL, (LPBK_EN != 0) ? 32'h101 : 32'h1);
          if (LPBK_EN != 0) begin
            // frames of zeros until the words are in the FIFO, then the words from slot 0 on
            wait_m(40); rx.delete(); z = 0; for (int i = 0; i < 4 * LINES; i++) begin words[i] = 1 + rnd32() % 255; wr32(U(0, R_DATA), words[i]); end
            for (int t = 0; t < 400 && rx.size() < z + 4 * LINES; t++) begin
              rd32(U(1, R_STS), st);
              if (st[27:16] != 0) begin rd32(U(1, R_DATA), v); rx.push_back(v); if (v == 0 && z == rx.size() - 1) z++; end
            end
            ok = (rx.size() == z + 4 * LINES) && (z % (2 * LINES) == 0);
            for (int i = 0; i < 4 * LINES; i++) if (ok && rx[z + i] !== words[i]) ok = 0;
            if (!ok) c[3]++;
          end
          else wait_m(100);
          // at least three frames after the reset: a cause is allowed only when the slave was reset before the clock master
          rd32(R_IRAW, v); ok = 1;
          if (v[I_SYNC]) begin if (csrst[1] < csrst[0]) n_skew++; else ok = 0; wr32(R_IRAW, 32'hFFFF); end
          wait_m(200);
          rd32(R_IRAW, v); if (v[I_SYNC]) ok = 0; if (!ok) c[1]++;
          rd32(U(0, R_STS), v); rd32(U(1, R_STS), st); if (!v[0] || !st[0]) c[2]++;
        end
        check(c[1] == 0, $sformatf("N51-6 fmt %0d bpol %0d: sync error after a global soft reset at %0d of 40 places", f, bp, c[1]));
        check(c[2] == 0, $sformatf("N51-7 fmt %0d bpol %0d: not busy after a global soft reset at %0d of 40 places", f, bp, c[2]));
        if (LPBK_EN != 0) check(c[3] == 0, $sformatf("N51-8 fmt %0d bpol %0d: words wrong after a global soft reset at %0d of 40 places", f, bp, c[3]));
        if (n_skew != 0) $display("  N51-6 fmt %0d bpol %0d: %0d of 40 places with the sync cause of ASM-028 (slave reset before the clock master)", f, bp, n_skew);
        // the same reset with both units disabled first, step S14
        for (int d = 0; d < 40; d += 4) begin
          feat_reset(0); dtx.master = 0; drx.master = 0;
          for (int u = 0; u < 2; u++) cfg_unit(u, f, 2, 8, 8, 0, 0, 32'hFFFFFFFF, 1, bp, 3, 1, 0, 1);
          unit_en(1, (1 << C_SHR) | (1 << C_AUTO)); wait_m(20); unit_en(0, (1 << C_ROLE) | (1 << C_AUTO));
          wait_m(100 + d); wr32(R_IRAW, 32'hFFFF);
          wr32(U(1, R_CTRL), (1 << C_SHR) | (1 << C_AUTO)); wait_busy(1, 0); wr32(U(0, R_CTRL), (1 << C_ROLE) | (1 << C_AUTO)); wait_busy(0, 0);
          rd32(U(0, R_STS), v); rd32(U(1, R_STS), st); ok = !v[0] && !st[0]; rd32(R_IRAW, v); if (v[I_SYNC]) ok = 0;
          soft_reset_all();
          unit_en(1, (1 << C_SHR) | (1 << C_AUTO)); wait_m(20); unit_en(0, (1 << C_ROLE) | (1 << C_AUTO)); wait_m(200);
          rd32(R_IRAW, v); if (v[I_SYNC]) ok = 0;
          rd32(U(0, R_STS), v); rd32(U(1, R_STS), st); if (!v[0] || !st[0] || st[27:16] == 0) ok = 0;
          if (!ok) c[4]++;
        end
        check(c[4] == 0, $sformatf("N51-9 fmt %0d bpol %0d: sync error, or a unit not idle or not running, with the sequence of step S14 at %0d of 10 places", f, bp, c[4]));
      end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-059  Slave start with a frame sync that does not change together with the bit clock
Priority            : 1 (BUG-014: every word one bit late with a common codec as clock master)
Purpose             : the first frame is taken from its first bit for every delay of the frame sync that the I2S bus allows
Requirements        : REQ-FUNC-018, REQ-FUNC-004 to REQ-FUNC-008, REQ-FUNC-022, ASM-014, section 17.1.2, REF-006
Configuration       : every build; formats 0 to 5 (format 1 only without PARA_I2S_FMT_EXT_EN), both clock polarities,
                      2 slots of 8 bits; bit clock at the smallest legal ratio (8, or 10 with PARA_I2S_SYNC_DEPTH = 3) and 24
Software flow       : 1 reset; 2 write frame, sync, clock, mask, FIFO registers; 3 write the transmit words;
                      4 enable the units; 5 start the clock master; 6 read causes, level and receive words
Stimulus            : the model starts the bus with a frame after the units wait in ARM. Its frame sync reaches the IP 0 to
                      45 % of the bit clock period after the launch edge, or 0.4 master clock cycles before it, at 4 phases of
                      the master clock. The delay ends at least one master clock cycle before the sample edge.
Checks (each summed over the delays and phases; failure = one or more wrong starts)
  N59-1 receive: the first K frames are complete, from slot 0 of frame 0, in order   (REQ-FUNC-018, REQ-FUNC-003)
  N59-2 transmit: the words are in order                              (REQ-FUNC-018, REQ-FUNC-003)
  N59-3 transmit: the first word is in slot 0 of frame 0              (REQ-FUNC-004 to 008)
  N59-4 no sync error cause                                           (REQ-FUNC-022)
  N59-5 both units are busy before and after the start                (OP-001)
  N59-6 transmit: the first bit is right when it can arrive before the sample edge: delay + (PARA_I2S_SYNC_DEPTH + 1.1)
        cycles below half a bit clock. Formats 2, 4 and 0 without the early sync launch this bit with the frame sync
        edge; with a later edge only this one bit may be wrong, N59-2 masks it, and the number of cases is printed
Expected end state  : both units run aligned to the frames of the model
Defect targeted     : BUG-014; injected bugs M61, M62
Oracle              : i2s_dev as master, source and capture; qualified by tb_i2s_dev_qual.sv
Not covered         : a frame sync that changes less than one master clock cycle before the sample edge (outside ASM-014)
Replay              : verificationbuild.sh n --group=N ; Vtb_i2s +TEST=T059 +SEED=1
Waveform            : +TEST=T059 +SHORT +VCD=<file> runs one start (format 1, ratio 24, delay 45 %)
--------------------------------------------------------------------------------------- */
task automatic t_start_skew();
  int  hp, k_fr, nw, n_case, first_bad, lat, n_msb; int c [1:6]; bit ok, sh, late_fmt, msb_ok; logic [31:0] v, st, x;
  int  pct [0:5]; logic [31:0] ew [0:63];
  begin
    begin_test("TEST-059 slave start, frame sync beside the bit clock", "BUG-014 REQ-FUNC-018 REQ-FUNC-004..008 REQ-FUNC-022");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); k_fr = (DEPTH / 2 < 3) ? DEPTH / 2 : 3; nw = k_fr * 2 * LINES;
    pct = '{-1, 0, 8, 20, 30, 45};
    for (int i = 0; i < 64; i++) ew[i] = 32'h80 | (i + 1);                // the first bit of every word is 1
    for (int f = 0; f < 6; f++) for (int bp = 0; bp < 2; bp++) for (int r = 0; r < 2; r++)
      if ((FMT_EXT_EN != 0 || f == 1) && (!sh || (f == 1 && bp == 0 && r == 1))) begin
        for (int i = 1; i <= 6; i++) c[i] = 0;
        n_case = 0; n_msb = 0; first_bad = -100; hp = (r == 1) ? 12 : (SYNC_DEPTH == 3) ? 5 : 4;
        for (int d = 0; d < 6; d++) for (int fse = 0; fse < ((f == 0) ? 2 : 1); fse++) for (int ph = 0; ph < 4; ph++)
          if (!sh || (d == 5 && ph == 1)) begin
            late_fmt = (f == 2 || f == 4 || (f == 0 && fse == 0));
            lat = (pct[d] <= 0) ? 0 : pct[d] * 2 * hp * TM_PS / 100;
            if (lat > (hp - 1) * TM_PS - 50) lat = (hp - 1) * TM_PS - 50;
            feat_reset(f < 3); n_case++; ws_lat = lat; bc_lat = (pct[d] < 0) ? 4 * TM_PS / 10 : 0;
            dev_cfg(0, f, 2, 8, 8, bp, 3, 1, fse, 32'hFFFFFFFF); dev_cfg(1, f, 2, 8, 8, bp, 3, 1, fse, 32'hFFFFFFFF);
            dtx.hp_ps = hp * TM_PS; drx.hp_ps = hp * TM_PS; dtx.cap_en = 1; drx.src_en = 1;
            for (int i = 0; i < 60; i++) drx.src_q.push_back(ew[i]);
            for (int u = 0; u < 2; u++) if ((u == 0) ? TX_EN != 0 : RX_EN != 0)
              cfg_unit(u, f, 2, 8, 8, 0, 0, 32'hFFFFFFFF, 2, bp, 3, 1, fse, 1);
            if (TX_EN != 0) for (int i = 0; i < nw; i++) wr32(U(0, R_DATA), ew[i]);
            dtx.master = 1; drx.master = 1; wait_m(20); wr32(R_IRAW, 32'hFFFF);
            if (TX_EN != 0) unit_en(0, 1 << C_AUTO);
            if (RX_EN != 0) unit_en(1, 1 << C_AUTO);
            wait_m(40); ok = 1;
            if (TX_EN != 0) begin rd32(U(0, R_STS), st); ok &= st[0]; end
            if (RX_EN != 0) begin rd32(U(1, R_STS), st); ok &= st[0]; end
            wait_m(1); #(((2 * ph + 1) * TM_PS / 8 + 13) * 1ps); dtx.run = 1; drx.run = 1;
            wait_m((k_fr + 1) * 32 * hp + 40);
            rd32(R_IRAW, v); if (v[I_SYNC]) c[4]++;
            if (TX_EN != 0) begin rd32(U(0, R_STS), st); ok &= st[0]; end
            if (RX_EN != 0) begin rd32(U(1, R_STS), st); ok &= st[0]; end
            if (!ok) c[5]++;
            if (RX_EN != 0) begin
              rd32(U(1, R_STS), st); ok = (st[27:16] >= nw);
              for (int i = 0; i < nw; i++) begin rd32(U(1, R_DATA), v); if (v !== ew[i]) ok = 0; end
              if (!ok) begin c[1]++; if (first_bad == -100) first_bad = lat; end
            end
            if (TX_EN != 0) begin
              if (dtx.cap_val.size() < nw) begin c[2]++; c[3]++; end
              else begin
                msb_ok = 1; ok = 1;
                for (int i = 0; i < nw; i++) begin
                  x = dtx.cap_val[i];
                  if (late_fmt && i < LINES && !x[7]) begin msb_ok = 0; x[7] = 1'b1; end
                  if (x !== ew[i]) ok = 0;
                end
                if (!ok) begin c[2]++; if (first_bad == -100) first_bad = lat; end
                if (dtx.cap_slot[0] != 0 || dtx.cap_frame[0] != 0 || dtx.cap_line[0] != 0) c[3]++;
                if (!msb_ok) begin n_msb++; if (lat + bc_lat + (10 * SYNC_DEPTH + 11) * TM_PS / 10 < hp * TM_PS) c[6]++; end
              end
            end
            dtx.run = 0; drx.run = 0; wait_m(2 * hp + 2); ws_lat = 0; bc_lat = 0;
          end
        if (RX_EN != 0) check(c[1] == 0, $sformatf("N59-1 fmt %0d bpol %0d ratio %0d receive: words wrong at %0d of %0d starts, first at a delay of %0d ps", f, bp, 2 * hp, c[1], n_case, first_bad));
        if (TX_EN != 0) begin
          check(c[2] == 0, $sformatf("N59-2 fmt %0d bpol %0d ratio %0d transmit: words wrong at %0d of %0d starts, first at a delay of %0d ps", f, bp, 2 * hp, c[2], n_case, first_bad));
          check(c[3] == 0, $sformatf("N59-3 fmt %0d bpol %0d ratio %0d transmit: first word in a wrong place at %0d of %0d starts", f, bp, 2 * hp, c[3], n_case));
          check(c[6] == 0, $sformatf("N59-6 fmt %0d bpol %0d ratio %0d transmit: first bit wrong at %0d of %0d starts", f, bp, 2 * hp, c[6], n_case));
          if (n_msb != 0) $display("  FIRST BIT fmt %0d bpol %0d ratio %0d: too late for the sample edge at %0d of %0d starts", f, bp, 2 * hp, n_msb, n_case);
        end
        check(c[4] == 0, $sformatf("N59-4 fmt %0d bpol %0d ratio %0d: sync error at %0d of %0d starts", f, bp, 2 * hp, c[4], n_case));
        check(c[5] == 0, $sformatf("N59-5 fmt %0d bpol %0d ratio %0d: not busy at %0d of %0d starts", f, bp, 2 * hp, c[5], n_case));
      end
    end_test();
  end
endtask
