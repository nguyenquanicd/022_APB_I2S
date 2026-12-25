// =====================================================================================
// Tests TEST-040 to TEST-046 (group M): situations that the code coverage run of 2026-12-23 did not reach, and the
// corrections of BUG-010, BUG-011 and BUG-012.
// Expected values come from the requirements named in each test, not from the RTL.
// =====================================================================================

// Tagged stream of a slave test: word n carries n + 1, so a sample shows its frame, slot and line. A frame has two slots.
int cov_n = 0;                                    // words written to the transmitter or read from the receiver
int cov_bad = 0;                                  // words that are not in their slot and line, or out of order
int cov_lost = 0;                                 // words missing between two received words
int cov_last = 0;
task automatic cov_word(input int v, input int pos);     // pos: slot x LINES + line
  begin
    if (v <= cov_last || (v - 1) % (2 * LINES) != pos) cov_bad++;
    else cov_lost += v - cov_last - 1;
    cov_last = v;
  end
endtask
// run a slave for a number of frames of the device; keeps the FIFO of the unit filled or drained
task automatic cov_run(input int u, input int frames);
  logic [31:0] st, d; longint g;
  begin
    g = ((u == 0) ? dtx.gt : drx.gt) + 32 * frames;
    while (((u == 0) ? dtx.gt : drx.gt) < g) begin
      rd32(U(u, R_STS), st);
      if (u == 0) begin
        if (st[27:16] + 2 * LINES <= DEPTH * LINES) for (int i = 0; i < 2 * LINES; i++) begin cov_n++; wr32(U(0, R_DATA), cov_n); end
      end else if (!st[1]) begin rd32(U(1, R_DATA), d); cov_word(d, cov_n % (2 * LINES)); cov_n++; end
      wait_m(10);
    end
  end
endtask
// start a slave unit (Philips, two slots of 16 bits) with the device as master; bit clock = master clock / 32
task automatic cov_slave(input int u, input int tmo);
  begin
    feat_reset(0); cov_n = 0; cov_bad = 0; cov_lost = 0; cov_last = 0;
    dev_cfg(u, 1, 2, 16, 16, 0, 1, 0, 1, 32'h3);
    cfg_unit(u, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 1);
    wr32(U(u, R_TMO), tmo);
    if (u == 0) begin
      dtx.cap_en = 1; dtx.master = 1; dtx.hp_ps = 16 * TM_PS;
      for (int i = 0; i < 2 * LINES; i++) begin cov_n++; wr32(U(0, R_DATA), cov_n); end
    end else begin
      drx.src_en = 1; drx.master = 1; drx.hp_ps = 16 * TM_PS;
      for (int i = 0; i < 64 * LINES; i++) drx.src_q.push_back(i + 1);
    end
    unit_en(u, 1 << C_AUTO); wait_apb(20);
    if (u == 0) dtx.run = 1; else drx.run = 1;
  end
endtask
// the captured samples of the transmitter: zeros are frames without data
task automatic cov_tx_eval();
  begin
    cov_last = 0;
    for (int i = 0; i < dtx.cap_val.size(); i++)
      if (dtx.cap_val[i] != 0) cov_word(dtx.cap_val[i], dtx.cap_slot[i] * LINES + dtx.cap_line[i]);
  end
endtask
task automatic cov_stop(input int u);
  begin unit_dis(u); dtx.run = 0; drx.run = 0; end
endtask

// ---------------------------------------------------------------- TEST-040 enabled again before the unit has stopped
// The disable takes effect at the end of the frame, so the enables that follow come while the unit still runs. Every enable
// latches the configuration (REQ-FUNC-002): the unit must run with the configuration of the last one.
task automatic t_reenable();
  int dv [0:2]; int t, n; logic [31:0] v;
  begin
    begin_test("TEST-040 enabled again while stopping", "REQ-FUNC-002 REQ-FUNC-026 REQ-FUNC-027 REQ-CDC-002");
    for (int u = 0; u < 2; u++) if (MASTER_EN != 0 && ((u == 0) ? (TX_EN != 0) : (RX_EN != 0)))
      for (int c = 0; c < 3; c++) begin
        // 0: enabled again once with a new divider; 1: twice with the same divider; 2: twice with a new divider each time
        dv[0] = (c == 1) ? 4 : 8; dv[1] = 4; dv[2] = (c == 2) ? 2 : 4;
        feat_reset(0);
        cfg_unit(u, 1, 2, 16, 16, 0, 0, 32'h3, dv[0], 0, 1, 0, 1, 4);
        unit_en(u, (1 << C_ROLE) | (1 << C_AUTO));
        t = 0; while (wst[u].size() < 2 && t < 4000) begin wait_m(1); t++; end
        check(wst[u].size() == 2 && wst[u][1] - wst[u][0] == 64 * dv[0], $sformatf("unit %0d case %0d: runs with the first divider", u, c));
        wait_m(16 * dv[0]);                        // inside the second frame: the unit stops much later than the writes below
        for (int k = 1; k <= ((c == 0) ? 1 : 2); k++) begin
          wr32(U(u, R_CTRL), 1 << C_ROLE); wr32(U(u, R_CLK), dv[k]); unit_en(u, (1 << C_ROLE) | (1 << C_AUTO));
        end
        rd32(U(u, R_STS), v); check(v[0], $sformatf("unit %0d case %0d: busy", u, c));
        wait_m(64 * dv[0] + 400);                 // the old frame ends
        wst[u].delete(); wait_m(64 * 4 * 6);
        check(wst[u].size() >= 5 && off_grid(u, 64 * dv[2]) == 0,
              $sformatf("unit %0d case %0d: %0d frames, frame period %0d master clocks, expected %0d (configuration of the last enable)",
                        u, c, wst[u].size(), (wst[u].size() > 1) ? wst[u][1] - wst[u][0] : 0, 64 * dv[2]));
        unit_dis(u);
        // a normal stop and start afterwards uses its own configuration
        wr32(U(u, R_CLK), 3); unit_en(u, (1 << C_ROLE) | (1 << C_AUTO)); wait_m(300);
        wst[u].delete(); wait_m(64 * 3 * 4);
        check(wst[u].size() >= 3 && off_grid(u, 64 * 3) == 0, $sformatf("unit %0d case %0d: correct divider after a complete stop", u, c));
        unit_dis(u);
      end
    // Fast APB clock (4 periods in one master clock cycle): the enable is low for less than one master clock cycle.
    for (int u = 0; u < 2; u++) if (MASTER_EN != 0 && ((u == 0) ? (TX_EN != 0) : (RX_EN != 0))) begin
      apb_ps = 2500;
      for (int p = 0; p < 8; p++) begin                // one or two new enables in several phases of the two clocks
        feat_reset(0); cfg_unit(u, 1, 2, 16, 16, 0, 0, 32'h3, 4, 0, 1, 0, 1, 4);
        unit_en(u, (1 << C_ROLE) | (1 << C_AUTO)); wait_m(400); wait_apb(p);
        if (p[0]) begin wr32(U(u, R_CLK), 3); wr32(U(u, R_CTRL), 1 << C_ROLE); unit_en(u, (1 << C_ROLE) | (1 << C_AUTO)); end
        wr32(U(u, R_CLK), 2); wr32(U(u, R_CTRL), 1 << C_ROLE); unit_en(u, (1 << C_ROLE) | (1 << C_AUTO));
        wait_m(700); wst[u].delete(); wait_m(64 * 2 * 4);
        check(wst[u].size() >= 3 && off_grid(u, 128) == 0, $sformatf("unit %0d fast APB phase %0d: frame period %0d, expected 128", u, p, (wst[u].size() > 1) ? wst[u][1] - wst[u][0] : 0));
      end
      for (int g = 0; g <= 60; g++) begin              // new enable at every distance from the first start
        feat_reset(0); cfg_unit(u, 1, 2, 16, 16, 0, 0, 32'h3, 3, 0, 1, 0, 1, 4);
        unit_en(u, (1 << C_ROLE) | (1 << C_AUTO)); wr32(U(u, R_CLK), 1); wait_apb(g);
        wr32(U(u, R_CTRL), 1 << C_ROLE); unit_en(u, (1 << C_ROLE) | (1 << C_AUTO));
        wait_m(500); wst[u].delete(); wait_m(64 * 4);
        check(wst[u].size() >= 3 && off_grid(u, 64) == 0, $sformatf("unit %0d new enable %0d APB cycles after the start: frame period %0d, expected 64", u, g, (wst[u].size() > 1) ? wst[u][1] - wst[u][0] : 0));
      end
      apb_ps = 13000;
      // a waiting enable that is taken back: the unit stops and stays stopped
      feat_reset(0); cfg_unit(u, 1, 2, 16, 16, 0, 0, 32'h3, 4, 0, 1, 0, 1, 4);
      unit_en(u, (1 << C_ROLE) | (1 << C_AUTO)); wait_m(400);
      wr32(U(u, R_CTRL), 1 << C_ROLE); unit_en(u, (1 << C_ROLE) | (1 << C_AUTO)); unit_dis(u);
      n = wst[u].size(); wait_m(1000); rd32(U(u, R_STS), v);
      check(!v[0] && wst[u].size() == n, $sformatf("unit %0d: a waiting enable that is taken back does not start the unit", u));
      // a slave without bit clock cannot stop; the soft reset starts it with the new configuration (here: master)
      feat_reset(0); cfg_unit(u, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4); dtx.hp_ps = 8 * TM_PS; drx.hp_ps = 8 * TM_PS;
      if (u == 0) dtx.master = 1; else drx.master = 1;
      unit_en(u, 1 << C_AUTO); wait_apb(20); if (u == 0) dtx.run = 1; else drx.run = 1;
      wait_m(900); dtx.clk_stop = 1; drx.clk_stop = 1; wait_m(100);
      wr32(U(u, R_CTRL), 0); unit_en(u, (1 << C_ROLE) | (1 << C_AUTO)); wait_m(300);
      wr32(U(u, R_CTRL), (1 << C_ROLE) | (1 << C_AUTO) | (1 << C_SRST) | 1); wait_m(300);
      wst[u].delete(); wait_m(64 * 2 * 4);
      check(wst[u].size() >= 3 && off_grid(u, 128) == 0, $sformatf("unit %0d: the soft reset of a hung slave starts the new configuration (%0d frames)", u, wst[u].size()));
      dtx.clk_stop = 0; drx.clk_stop = 0; dtx.run = 0; drx.run = 0; wait_m(20); dtx.master = 0; drx.master = 0;
    end
    // both units enabled again as a group while they still run: they start again together
    if (MASTER_EN != 0 && TX_EN != 0 && RX_EN != 0) begin
      feat_reset(0);
      cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'h3, 4, 0, 1, 0, 1, 4); cfg_unit(1, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
      unit_en(0, (1 << C_ROLE) | (1 << C_AUTO)); unit_en(1, (1 << C_ROLE) | (1 << C_AUTO)); wait_m(400); c_oe[0] = 0; c_oe[1] = 0;
      wr32(U(0, R_CTRL), 0); wr32(U(1, R_CTRL), 0);
      for (int u = 0; u < 2; u++) unit_en(u, (1 << C_ROLE) | (1 << C_AUTO) | (1 << C_GRP));
      wait_m(800);
      check(c_oe[0] != 0 && c_oe[0] == c_oe[1], $sformatf("group start after a quick restart: same cycle (%0d, %0d)", c_oe[0], c_oe[1]));
      unit_dis(0); unit_dis(1);
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-041 reserved frame formats
task automatic t_fmt_rsvd();
  begin
    begin_test("TEST-041 reserved frame formats 6 and 7", "REQ-FUNC-004 (module description: reserved values act as Philips)");
    for (int f = 6; f < 8; f++) for (int m = 0; m < 2; m++) begin
      tx_scn($sformatf("tx format %0d master %0d", f, m), f, 2, 16, 16, 0, 0, 32'hFFFFFFFF, m[0], 3, 0, 1, 0, 1, 2, 0, 16);
      rx_scn($sformatf("rx format %0d master %0d", f, m), f, 2, 24, 16, 0, 0, 32'hFFFFFFFF, m[0], 3, 0, 1, 0, 1, 2, 16);
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-042 missing frame sync of a slave
task automatic t_ws_miss();
  logic [31:0] v; int n0;
  begin
    begin_test("TEST-042 missing frame sync", "REQ-FUNC-022 REQ-ERR-001 ERR-004 ASM-014");
    for (int u = 0; u < 2; u++) if ((u == 0) ? (TX_EN != 0) : (RX_EN != 0)) begin
      cov_slave(u, 0); cov_run(u, 3);
      rd32(R_IRAW, v); check(!v[I_SYNC], $sformatf("unit %0d: no sync error before", u));
      // the frame sync of one frame is left out; both changes are made while the frame sync is inactive anyway
      while (((u == 0) ? dtx.gt : drx.gt) % 32 != 20) wait_m(1);
      dtx.ws_miss = 1; drx.ws_miss = 1; cov_run(u, 1); dtx.ws_miss = 0; drx.ws_miss = 0;
      rd32(R_IRAW, v); check(v[I_SYNC], $sformatf("unit %0d: a missing frame sync sets the sync cause", u));
      rd32(U(u, R_STS), v); check(v[4] && v[0], $sformatf("unit %0d: sync flag set, the unit stays busy", u));
      wr32(U(u, R_STS), 32'h10); wr32(R_IRAW, 1 << I_SYNC);
      n0 = cov_n; cov_run(u, 4);
      if (u == 0) cov_tx_eval();
      check(cov_bad == 0, $sformatf("unit %0d: %0d words out of order or in a wrong slot", u, cov_bad));
      check(cov_lost <= 2 * LINES && cov_lost % (2 * LINES) == 0, $sformatf("unit %0d: %0d words lost, at most the frame without frame sync", u, cov_lost));
      check(cov_n - n0 >= 4 * LINES, $sformatf("unit %0d: the stream goes on at the next frame sync (%0d words)", u, cov_n - n0));
      rd32(R_IRAW, v); check(!v[I_SYNC] && !v[I_TXUND] && !v[I_RXOVR], $sformatf("unit %0d: no other cause (raw %h)", u, v));
      cov_stop(u);
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-043 hung bit clock of a slave
task automatic t_hung_slave();
  logic [31:0] v; int n0;
  begin
    begin_test("TEST-043 hung bit clock", "REQ-FUNC-023 ERR-005");
    for (int u = 0; u < 2; u++) if ((u == 0) ? (TX_EN != 0) : (RX_EN != 0)) begin
      cov_slave(u, 3); cov_run(u, 3);
      rd32(R_IRAW, v); check(!v[I_HUNG], $sformatf("unit %0d: no hung cause while the clock runs", u));
      dtx.clk_stop = 1; drx.clk_stop = 1;
      wait_m(3 * 256 - 48);
      rd32(R_IRAW, v); check(!v[I_HUNG], $sformatf("unit %0d: no hung cause before the timeout", u));
      wait_m(120);
      rd32(R_IRAW, v); check(v[I_HUNG] == (HUNG_EN != 0), $sformatf("unit %0d: hung cause after the timeout", u));
      rd32(U(u, R_STS), v); check(v[5] == (HUNG_EN != 0) && v[0], $sformatf("unit %0d: hung flag set, the unit stays busy", u));
      wr32(U(u, R_STS), 32'h20); wr32(R_IRAW, 1 << I_HUNG); wait_m(3 * 256 + 100);
      rd32(R_IRAW, v); check(!v[I_HUNG], $sformatf("unit %0d: the cause is set once for one interruption", u));
      dtx.clk_stop = 0; drx.clk_stop = 0;
      n0 = cov_n; cov_run(u, 4);
      if (u == 0) cov_tx_eval();
      check(cov_bad == 0 && cov_lost == 0, $sformatf("unit %0d: the stream goes on without loss (%0d wrong, %0d lost)", u, cov_bad, cov_lost));
      check(cov_n - n0 >= 4 * LINES, $sformatf("unit %0d: %0d words after the clock came back", u, cov_n - n0));
      cov_stop(u);
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-044 ways out of the error state (auto restart off):
// x = 0: disable, then flush and enable; x = 1: flush of the enabled receiver (TEST-009 has it for the transmitter)
task automatic t_err_dis();
  logic [31:0] v, d; int t, ok, role, cause;
  begin
    begin_test("TEST-044 disable and flush in the error state", "REQ-FUNC-014 REQ-FUNC-015 REQ-FUNC-026 ERR-001 ERR-003");
    for (int x = 0; x < 2; x++) for (int u = 0; u < 2; u++) for (int m = 0; m < 2; m++) if (((u == 0) ? (TX_EN != 0) : (RX_EN != 0)) && (m == 0 || MASTER_EN != 0) && (x == 0 || u == 1)) begin
      feat_reset(0); role = m << C_ROLE; cause = (u == 0) ? I_TXUND : I_RXOVR;
      dev_cfg(u, 1, 2, 16, 16, 0, 1, 0, 1, 32'h3);
      cfg_unit(u, 1, 2, 16, 16, 0, 0, 32'h3, 8, 0, 1, 0, 1, 1);
      if (u == 0) begin
        dtx.cap_en = 1; dtx.master = !m[0]; dtx.div = 8; dtx.hp_ps = 8 * TM_PS;
        for (int i = 0; i < 2 * LINES; i++) wr32(U(0, R_DATA), 32'hA000 + i);
      end else begin
        drx.src_en = 1; drx.master = !m[0]; drx.div = 8; drx.hp_ps = 8 * TM_PS;
        for (int i = 0; i < 128 * LINES; i++) drx.src_q.push_back(32'h1000 + i);
      end
      if (m == 0) begin unit_en(u, role); wait_apb(20); end
      if (u == 0) dtx.run = 1; else drx.run = 1;
      if (m == 1) unit_en(u, role);               // the device follows the pins from the first frame on
      t = 0; v = 0; while (!v[cause] && t < 400) begin wait_m(100); rd32(R_IRAW, v); t++; end
      check(v[cause], $sformatf("unit %0d master %0d: the error cause is set (auto restart off)", u, m));
      wait_m(700); rd32(U(u, R_STS), v); check(v[0], $sformatf("unit %0d master %0d: busy in the error state", u, m));
      if (x == 0) begin
        wr32(U(u, R_CTRL), role); wait_m(100); rd32(U(u, R_STS), v);
        check(!v[0], $sformatf("unit %0d master %0d: the disable ends the error state and busy", u, m));
      end
      if (u == 1) begin
        check(v[27:16] == DEPTH * LINES, $sformatf("master %0d: the received words are kept (%0d)", m, v[27:16]));
        ok = 1; for (int i = 0; i < DEPTH * LINES; i++) begin rd32(U(1, R_DATA), d); if (d !== 32'h1000 + i) ok = 0; end
        check(ok == 1, $sformatf("master %0d: the kept words are correct", m));
      end
      if (x == 0) flush_unit(u, role);
      else begin wr32(U(u, R_CTRL), role | (1 << C_FLUSH) | 1); wait_m(100); end
      wr32(R_IRAW, 1 << cause);
      if (u == 0) begin
        dtx.reset_tracker(); dtx.cap_val.delete(); dtx.cap_slot.delete();
        for (int i = 0; i < 2 * LINES; i++) wr32(U(0, R_DATA), 32'hC000 + i);
      end else if (x == 0) drx.reset_tracker();
      if (x == 0) unit_en(u, role);
      if (u == 0) begin
        wait_m(512 * 3); ok = 0;
        for (int i = 0; i + 2 * LINES <= dtx.cap_val.size() && ok == 0; i++) if (dtx.cap_val[i] === 32'hC000) begin
          ok = (dtx.cap_slot[i] == 0); for (int j = 1; j < 2 * LINES; j++) if (dtx.cap_val[i + j] !== 32'hC000 + j) ok = 0;
          break;
        end
        check(ok == 1, $sformatf("master %0d: the new words are sent from the first slot", m));
      end else begin
        t = 0; v = 0; while (v[27:16] < 2 * LINES && t < 200) begin wait_m(50); rd32(U(1, R_STS), v); t++; end
        rd32(U(1, R_DATA), d); ok = (d >= 32'h1000) && ((d - 32'h1000) % (2 * LINES) == 0);
        for (int i = 1; i < 2 * LINES; i++) begin rd32(U(1, R_DATA), v); if (v !== d + i) ok = 0; end
        check(ok == 1, $sformatf("master %0d: reception starts again with the first slot of a frame (first word %h)", m, d));
      end
      cov_stop(u);
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-045 disable of a master at every place of a frame
// The unit finishes its frame (REQ-FUNC-027) and every frame sync that it starts belongs to a complete frame: the number of
// bit clocks is 32 per frame sync plus a constant for the format (and at most one idle bit clock), which is taken from a disable in the middle of a frame.
int   nbk [0:1] = '{0, 0};                        // bit clock pulses driven by each unit
logic bkq [0:1] = '{1'b0, 1'b0};
always @(posedge clk_mclk) begin
  if (bclk_tx_oe && bclk_tx && !bkq[0]) nbk[0]++;
  if (bclk_rx_oe && bclk_rx && !bkq[1]) nbk[1]++;
  bkq[0] <= bclk_tx_oe & bclk_tx; bkq[1] <= bclk_rx_oe & bclk_rx;
end
task automatic t_stop_pos();
  int n0, k, kr, t, w, st, bad, runs; bit hi; logic [31:0] v;
  begin
    begin_test("TEST-045 disable at every place of a frame", "REQ-FUNC-020 REQ-FUNC-027");
    for (int u = 0; u < 2; u++) if (MASTER_EN != 0 && ((u == 0) ? (TX_EN != 0) : (RX_EN != 0)))
      for (int f = 0; f < 6; f++) if (FMT_EXT_EN != 0 || f == 1) begin
        hi = (f != 1 && f != 2); kr = -1; bad = 0; runs = 0;
        // a bit is 8 master clock cycles: first one disable in the middle (reference), then the frame boundary in steps
        // of 3 cycles and the rest of the frame in steps of 2 bits
        for (int d = -1; d < 256; d += (d < 0) ? 1 : (d < 24 || d >= 216) ? 3 : 16) begin
          w = (d < 0) ? 100 : d;
          feat_reset(hi); cfg_unit(u, f, 2, 16, 16, 0, 0, 32'h3, 4, 0, 1, 0, 1, 4);
          n0 = nbk[u]; unit_en(u, (1 << C_ROLE) | (1 << C_AUTO));
          t = 0; while (wst[u].size() < 1 && t < 1000) begin wait_m(1); t++; end
          wait_m(w); wr32(U(u, R_CTRL), 1 << C_ROLE); wait_m(300);
          t = 0; v = 1; while (v[0] && t < 40) begin wait_m(30); rd32(U(u, R_STS), v); t++; end
          st = wst[u].size(); k = nbk[u] - n0 - 32 * st; runs++;
          if (kr < 0 && d < 0) kr = k;
          if (v[0] || st < 1 || k < kr || k > kr + 1) begin   // one more idle bit clock after the frame is legal
            bad++;
            if (bad <= 2) $display("   format %0d unit %0d disable at cycle %0d: %0d frame syncs, %0d bit clocks", f, u, w, st, nbk[u] - n0);
          end
        end
        check(kr >= 0 && kr <= 2, $sformatf("unit %0d format %0d: complete frames in the reference (%0d extra bit clocks)", u, f, kr));
        check(bad == 0, $sformatf("unit %0d format %0d: %0d of %0d places with a frame sync without its frame", u, f, bad, runs));
      end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-046 underrun and overrun of a master, auto restart off
// Every frame sync that a master starts has its complete frame, also when an underrun or overrun occurs in that frame; then
// no frame sync follows until the flush (REQ-FUNC-014, REQ-FUNC-015, REQ-FUNC-027, BUG-012).
int     wlen  [0:1] = '{0, 0};                     // length of the running and of the last frame sync, master clock cycles
int     wlast [0:1] = '{0, 0};
longint cerr  [0:1] = '{0, 0};                     // cycle in which the engine enters the error state; 0: not since the reset
logic   errq  [0:1] = '{1'b0, 1'b0};
always @(posedge clk_mclk) begin
  if (ws_tx_oe && ws_tx === ws_lvl) wlen[0]++; else begin if (wlen[0] != 0) wlast[0] = wlen[0]; wlen[0] = 0; end
  if (ws_rx_oe && ws_rx === ws_lvl) wlen[1]++; else begin if (wlen[1] != 0) wlast[1] = wlen[1]; wlen[1] = 0; end
end
if (TX_EN != 0) begin : g_err0
  always @(posedge clk_mclk) begin
    if (dut.gen_tx.u_frame_0.reg_fsm_frame_current_state == 3 && !errq[0]) cerr[0] = mcyc;
    errq[0] <= (dut.gen_tx.u_frame_0.reg_fsm_frame_current_state == 3);
  end
end
if (RX_EN != 0) begin : g_err1
  always @(posedge clk_mclk) begin
    if (dut.gen_rx.u_frame_1.reg_fsm_frame_current_state == 3 && !errq[1]) cerr[1] = mcyc;
    errq[1] <= (dut.gen_rx.u_frame_1.reg_fsm_frame_current_state == 3);
  end
end
task automatic err_wait(input int u, output bit ok);  // waits for the error cause of the unit and clears it
  logic [31:0] v; int c, t;
  begin
    c = (u == 0) ? I_TXUND : I_RXOVR; t = 0; v = 0;
    while (!v[c] && t < 20000) begin wait_m(20); rd32(R_IRAW, v); t++; end
    ok = v[c]; wr32(R_IRAW, 1 << c);
  end
endtask
task automatic err_flush(input int u);                // flush of a unit that stays enabled
  begin wr32(U(u, R_CTRL), (1 << C_ROLE) | (1 << C_FLUSH) | 1); wait_m(100); end
endtask
task automatic err_start(input int u, input int fmt, input int sw, input logic [31:0] mask, input int dv, input int words_l);
  begin                                               // master with the device as slave; words_l words per line for the transmitter
    feat_reset(fmt != 1 && fmt != 2); cerr[u] = 0; wlast[u] = 0;
    dev_cfg(u, fmt, 2, sw, 16, 0, 1, 0, 1, mask); cfg_unit(u, fmt, 2, sw, 16, 0, 0, mask, dv, 0, 1, 0, 1, 4);
    if (u == 0) begin
      dtx.cap_en = 1; dtx.master = 0; dtx.run = 1;
      for (int i = 0; i < words_l * LINES; i++) wr32(U(0, R_DATA), i + 1);
    end else begin
      drx.src_en = 1; drx.master = 0; drx.run = 1;
      for (int i = 0; i < (2 * DEPTH + 16) * LINES; i++) drx.src_q.push_back(i + 1);
    end
    unit_en(u, 1 << C_ROLE);
  end
endtask
function automatic int cap_order(input int first, input int n);  // n captured words from the first slot of a frame, in order
  begin
    cap_order = 0;
    for (int i = 0; i + n <= dtx.cap_val.size(); i++) if (dtx.cap_val[i] === first) begin
      cap_order = (dtx.cap_slot[i] == 0);
      for (int j = 1; j < n; j++) if (dtx.cap_val[i + j] !== first + j) cap_order = 0;
      break;
    end
  end
endfunction
task automatic t_err_frame();
  int dv, fl, n, cut, wid, cnt, mis, again, tot, exp; bit ok; logic [31:0] v, d;
  begin
    begin_test("TEST-046 complete frame after an underrun or overrun", "REQ-FUNC-014 REQ-FUNC-015 REQ-FUNC-027 ERR-001 ERR-003");
    for (int u = 0; u < 2; u++) if (MASTER_EN != 0 && ((u == 0) ? (TX_EN != 0) : (RX_EN != 0))) begin
      // the error in the first (pl = 0) and in the last slot, slot width 16 and 32, every format, divider 1, 2 and 4
      for (int sw = 16; sw <= 32; sw += 16) for (int pl = 0; pl < 2; pl++) begin
        cut = 0; wid = 0; cnt = 0; mis = 0; again = 0; tot = 0;
        for (int f = 0; f < 6; f++) if (FMT_EXT_EN != 0 || f == 1) for (int k = 0; k < ((DEPTH > 16) ? 2 : 3); k++) begin
          dv = 1 << k; fl = 4 * sw * dv; tot++;
          err_start(u, f, sw, (u == 0) ? 32'h3 : (1 << pl), dv, 2 + pl);
          err_wait(u, ok); if (!ok) mis++;
          wait_m(fl * 3);
          n = wst[u].size(); exp = (u == 0) ? 2 : DEPTH + 1;
          if (n < exp || n > exp + ((u == 1 && pl == 1) ? 1 : 0)) cnt++;        // the next frame sync may be on its way
          if (cerr[u] == 0 || n == 0 || cerr[u] - wst[u][n - 1] < fl) cut++;
          if (wlast[u] != ((f == 1 || f == 2 || f == 4) ? sw * 2 * dv : 2 * dv)) wid++;
          rd32(R_IRAW, v); if (v[(u == 0) ? I_TXUND : I_RXOVR]) again++;
          if (u == 1) begin rd32(U(1, R_STS), v); if (v[27:16] != DEPTH * LINES) again++; end
          wait_m(fl * 2); if (wst[u].size() != n) cnt++;
          err_flush(u); wait_m(fl * 2); if (wst[u].size() <= n) mis++;
        end
        check(cut == 0, $sformatf("unit %0d slot width %0d error in slot %0d: %0d of %0d last frames are cut", u, sw, pl, cut, tot));
        check(wid == 0, $sformatf("unit %0d slot width %0d error in slot %0d: %0d of %0d last frame syncs have a wrong length", u, sw, pl, wid, tot));
        check(cnt == 0, $sformatf("unit %0d slot width %0d error in slot %0d: %0d of %0d wrong numbers of frame syncs", u, sw, pl, cnt, tot));
        check(mis == 0, $sformatf("unit %0d slot width %0d error in slot %0d: %0d missing causes or restarts after the flush", u, sw, pl, mis));
        check(again == 0, $sformatf("unit %0d slot width %0d error in slot %0d: %0d second causes or lost words", u, sw, pl, again));
      end
      // flush before the end of the frame with the error: no stop, same frame grid, new words from the first slot
      dv = 32; fl = 64 * dv; err_start(u, 1, 16, 32'h3, dv, 2); err_wait(u, ok); check(ok, $sformatf("unit %0d early flush: error cause", u));
      err_flush(u);
      if (u == 0) for (int i = 0; i < 4 * LINES; i++) wr32(U(0, R_DATA), 32'hC000 + i);
      wait_m(fl + fl / 2);
      check(cerr[u] == 0, $sformatf("unit %0d early flush: the unit does not enter the error state", u));
      if (u == 0) begin wait_m(fl * 2); check(cap_order(32'hC000, 4 * LINES) == 1, "early flush: the new words are sent from the first slot of a frame"); end
      else begin
        rd32(U(1, R_STS), v); check(v[27:16] >= 2 * LINES, $sformatf("early flush: words are stored again (%0d)", v[27:16]));
        rd32(U(1, R_DATA), v); ok = ((v - 1) % (2 * LINES) == 0);
        for (int i = 1; i < 2 * LINES; i++) begin rd32(U(1, R_DATA), d); if (d != v + i) ok = 0; end
        check(ok, $sformatf("early flush: the first stored word is of the first slot (%0d)", v));
      end
      check(off_grid(u, fl) == 0, $sformatf("unit %0d early flush: %0d frame syncs off the grid", u, off_grid(u, fl)));
      unit_dis(u);
      // a frame that was announced before the error stores nothing, although the FIFO has room again
      if (u == 1) begin
        dv = 16; fl = 64 * dv; err_start(1, 1, 16, 32'h2, dv, 0); err_wait(1, ok); check(ok, "announced frame: error cause");
        for (int i = 0; i < LINES; i++) rd32(U(1, R_DATA), v);
        wait_m(fl * 3); rd32(U(1, R_STS), v);
        check(v[27:16] == (DEPTH - 1) * LINES, $sformatf("announced frame: no word is stored (%0d words)", v[27:16]));
        check(wst[1].size() == DEPTH + 2 && cerr[1] - wst[1][$] >= fl, $sformatf("announced frame: it is complete (%0d frame syncs)", wst[1].size()));
        unit_dis(1);
      end
      // disable while the error is pending, then a new start; soft reset while the error is pending
      if (u == 0) begin
        dv = 16; fl = 64 * dv; err_start(0, 1, 16, 32'h3, dv, 2); err_wait(0, ok); check(ok, "disable: error cause");
        unit_dis(0);
        check(wst[0].size() == 2 && wlast[0] == 32 * dv, $sformatf("disable: the frame with the error is complete (%0d frame syncs, length %0d)", wst[0].size(), wlast[0]));
        flush_unit(0, 1 << C_ROLE); dtx.reset_tracker(); dtx.cap_val.delete(); dtx.cap_slot.delete(); dtx.cap_line.delete();
        for (int i = 0; i < 4 * LINES; i++) wr32(U(0, R_DATA), 32'hD000 + i);
        unit_en(0, 1 << C_ROLE); wait_m(fl * 5);
        check(cap_order(32'hD000, 4 * LINES) == 1 && wst[0].size() == 5, $sformatf("disable: the unit starts again (%0d frame syncs)", wst[0].size()));
        unit_dis(0);
        err_start(0, 1, 16, 32'h3, dv, 2); err_wait(0, ok); check(ok, "soft reset: error cause");
        for (int i = 0; i < 4 * LINES; i++) wr32(U(0, R_DATA), 32'hE000 + i);
        wr32(U(0, R_CTRL), (1 << C_ROLE) | (1 << C_SRST) | 1); n = wst[0].size(); wait_m(fl * 6);
        check(wst[0].size() >= n + 1 && cerr[0] != 0, $sformatf("soft reset: the unit starts again (%0d new frame syncs)", wst[0].size() - n));
        unit_dis(0);
      end
    end
    end_test();
  end
endtask
