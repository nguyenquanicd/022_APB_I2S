// =====================================================================================
// Version 1.1 tests TEST-024 to TEST-037. Expected values come from section 8.1 of
// rtl_ip_report.md and the requirements named in each test, not from the RTL.
// =====================================================================================
longint mcyc = 0;
always @(posedge clk_mclk) mcyc++;
// activation edges of a frame sync that the IP drives, in master clock cycles
longint wst [0:1][$];
logic   wsp [0:1] = '{1'b0, 1'b0};
bit     ws_lvl = 1;                       // active level of the frame sync in the running test
int     n_oe_pin = 0, n_sd_oe = 0;        // cycles with a clock/frame sync enable, with the data enable
longint c_oe [0:1] = '{0, 0};             // cycle of the last rise of each bit clock enable
logic   oe_q [0:1] = '{1'b0, 1'b0};
always @(posedge clk_mclk) begin
  if (ws_tx_oe && ws_tx === ws_lvl && wsp[0] !== ws_lvl) wst[0].push_back(mcyc);
  if (ws_rx_oe && ws_rx === ws_lvl && wsp[1] !== ws_lvl) wst[1].push_back(mcyc);
  wsp[0] <= ws_tx_oe ? ws_tx : ~ws_lvl; wsp[1] <= ws_rx_oe ? ws_rx : ~ws_lvl;
  if (bclk_tx_oe || ws_tx_oe || bclk_rx_oe || ws_rx_oe) n_oe_pin++;
  if (sdo_oe) n_sd_oe++;
  if (bclk_tx_oe && !oe_q[0]) c_oe[0] = mcyc;
  if (bclk_rx_oe && !oe_q[1]) c_oe[1] = mcyc;
  oe_q[0] <= bclk_tx_oe; oe_q[1] <= bclk_rx_oe;
end
function automatic int off_grid(input int u, input int period);
  int n;
  begin n = 0; for (int i = 1; i < wst[u].size(); i++) if (wst[u][i] - wst[u][i-1] != period) n++; off_grid = n; end
endfunction
task automatic feat_reset(input bit lvl);
  begin hw_reset(); ws_lvl = lvl; wst[0].delete(); wst[1].delete(); dtx.oe_en = 0; dtx.chk_en = 0; drx.chk_en = 0; dtx.cap_en = 0; drx.src_en = 0; rx_follow_tx = 0; end
endtask
// sample with a sequence number (never 0) and its position in the frame
function automatic logic [15:0] tagv(input int k, input int pos);
  return {12'(k + 1), 4'(pos)};
endfunction

// ---------------------------------------------------------------- TEST-024 frame grid (F-01, BUG-001)
task automatic t_grid();
  localparam int GAPS [0:5] = '{0, 37, 64, 90, 127, 300};
  logic [31:0] v;
  begin
    begin_test("TEST-024 frame grid", "F-01 BUG-001 REQ-FUNC-014 REQ-FUNC-015");
    if (MASTER_EN != 0) begin
      foreach (GAPS[g]) for (int div = 1; div <= 2; div++) begin
        if (TX_EN != 0) begin
          feat_reset(0);
          cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'h3, div, 0, 1, 0, 1, 4);   // I2S 2 x 16: 64 x div cycles
          for (int i = 0; i < 3 * LINES; i++) wr32(U(0, R_DATA), i + 1);
          unit_en(0, (1 << C_ROLE) | (1 << C_AUTO));
          wait_m(64 * div * 5);
          rd32(R_IRAW, v); sb(12, 1'b1, v[I_TXUND], "underrun cause set at the first skipped frame");
          wr32(R_IRAW, 32'hFFFF); wait_m(64 * div * 3);
          rd32(R_IRAW, v); check(!v[I_TXUND], "no second cause while the same starvation lasts");
          wait_m(GAPS[g]);
          for (int i = 0; i < 4 * LINES; i++) wr32(U(0, R_DATA), i + 100);
          wait_m(64 * div * 8);
          rd32(R_IRAW, v); check(v[I_TXUND], "a new starvation sets the cause again");
          rd32(U(0, R_STS), v); check(v[0], "the unit still runs");
          check(wst[0].size() >= 14, $sformatf("frame sync keeps running: %0d frames", wst[0].size()));
          check(off_grid(0, 64 * div) == 0, $sformatf("transmit master gap %0d div %0d: %0d frame starts off the grid", GAPS[g], div, off_grid(0, 64 * div)));
        end
        if (RX_EN != 0) begin
          int nf;
          feat_reset(0);
          nf = DEPTH / 2;
          cfg_unit(1, 1, 2, 16, 16, 0, 0, 32'h3, div, 0, 1, 0, 1, 4);
          unit_en(1, (1 << C_ROLE) | (1 << C_AUTO));
          wait_m(64 * div * (nf + 3) + GAPS[g]);
          rd32(R_IRAW, v); sb(12, 1'b1, v[I_RXOVR], "overrun cause set at the first dropped frame");
          for (int i = 0; i < 3 * LINES; i++) rd32(U(1, R_DATA), v);
          wait_m(64 * div * 4);
          for (int i = 0; i < 2 * LINES; i++) rd32(U(1, R_DATA), v);
          wait_m(64 * div * 4);
          check(wst[1].size() >= nf + 8, $sformatf("receive frame sync keeps running: %0d frames", wst[1].size()));
          check(off_grid(1, 64 * div) == 0, $sformatf("receive master gap %0d div %0d: %0d frame starts off the grid", GAPS[g], div, off_grid(1, 64 * div)));
        end
      end
      if (TX_EN != 0 && RX_EN != 0) begin                                // the receiver uses the clock of the transmitter
        feat_reset(0);
        cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4); cfg_unit(1, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
        for (int i = 0; i < 3 * LINES; i++) wr32(U(0, R_DATA), i + 1);
        unit_en(1, (1 << C_SHR) | (1 << C_AUTO)); unit_en(0, (1 << C_ROLE) | (1 << C_AUTO));
        wait_m(128 * (DEPTH / 2 + 4) + 50);
        for (int i = 0; i < 2 * LINES; i++) wr32(U(0, R_DATA), i + 1);
        for (int i = 0; i < 3 * LINES; i++) rd32(U(1, R_DATA), v);
        wait_m(128 * 5);
        rd32(R_IRAW, v); check(v[I_TXUND] && v[I_RXOVR] && !v[I_SYNC], $sformatf("shared clock: underrun and overrun, no sync error (raw %h)", v));
        check(off_grid(0, 128) == 0 && wst[0].size() >= DEPTH / 2 + 6, "shared clock: constant frame period through both errors");
      end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-025 slot order (F-01, BUG-008)
task automatic order_tx(input int fmt, input int nslot, input logic [31:0] mask, input int pack, input bit ipm, input int first);
  int en, spf, wpf, total, k, idx, bad, si, w;
  begin
    en = popc(mask, nslot); spf = en * LINES; wpf = wpf_of(nslot, mask, pack);
    total = wpf * ((first + wpf - 1) / wpf + 3);
    if (wpf <= DEPTH * LINES && en % (pack ? 2 : 1) == 0 && first < DEPTH * LINES) begin
      feat_reset(fmt == 1 ? 0 : 1); dev_cfg(0, fmt, nslot, 16, 16, 0, 1, 0, 1, mask);
      dtx.cap_en = 1; dtx.master = !ipm; dtx.div = 2; dtx.hp_ps = 8 * TM_PS;
      cfg_unit(0, fmt, nslot, 16, 16, 0, pack, mask, 2, 0, 1, 0, 1, 4);
      for (int i = 0; i < total; i++) begin                               // word i: slot group i / LINES, line i % LINES
        if (pack != 0) begin
          int s0; s0 = (i / LINES) * 2;
          words[i] = {tagv((s0 + 1) * LINES + i % LINES, ((s0 + 1) % en) * LINES + i % LINES), tagv(s0 * LINES + i % LINES, (s0 % en) * LINES + i % LINES)};
        end else words[i] = tagv(i, i % spf);
      end
      for (int i = 0; i < first; i++) wr32(U(0, R_DATA), words[i]);
      if (ipm) begin dtx.run = 1; unit_en(0, (1 << C_ROLE) | (1 << C_AUTO)); end
      else begin unit_en(0, 1 << C_AUTO); wait_apb(20); dtx.run = 1; end
      wait_m((ipm ? 64 : 256) * nslot * (first / wpf + 3));
      w = first;
      while (w < total) begin rd32(U(0, R_STS), r_); if (!r_[2]) begin wr32(U(0, R_DATA), words[w]); w++; end end
      wait_m((ipm ? 64 : 256) * nslot * (total / wpf + 3));
      k = 0; bad = 0;
      foreach (dtx.cap_val[i]) if (dtx.cap_val[i] != 0) begin
        idx = 0; for (int s = 0; s < dtx.cap_slot[i]; s++) if (mask[s]) idx++;
        if (dtx.cap_val[i][15:0] !== tagv(k, idx * LINES + dtx.cap_line[i])) bad++;
        k++;
      end
      sb(1, 1'b1, bad == 0, $sformatf("transmit fmt %0d slots %0d pack %0d master %0d first %0d: %0d of %0d samples in a wrong place", fmt, nslot, pack, ipm, first, bad, k));
      check(k == total * (pack ? 2 : 1), $sformatf("transmit first %0d: %0d samples sent, %0d expected", first, k, total * (pack ? 2 : 1)));
      dtx.run = 0;
    end
  end
endtask
task automatic order_rx(input int fmt, input int nslot, input logic [31:0] mask, input int pack, input bit ipm, input int first);
  int en, spf, wpf, n, bad, fr, frp, fpf, nread;
  logic [31:0] v;
  begin
    en = popc(mask, nslot); spf = en * LINES; wpf = wpf_of(nslot, mask, pack);
    if (wpf <= DEPTH * LINES && en % (pack ? 2 : 1) == 0) begin
      feat_reset(fmt == 1 ? 0 : 1); dev_cfg(1, fmt, nslot, 16, 16, 0, 1, 0, 1, mask);
      drx.src_en = 1; drx.master = !ipm; drx.div = 2; drx.hp_ps = 8 * TM_PS;
      for (int f = 0; f < 200; f++) for (int p = 0; p < spf; p++) drx.src_q.push_back({20'h0, 8'(f + 1), 4'(p)});
      cfg_unit(1, fmt, nslot, 16, 16, 0, pack, mask, 2, 0, 1, 0, 1, 4);
      if (ipm) begin drx.run = 1; unit_en(1, (1 << C_ROLE) | (1 << C_AUTO)); end
      else begin unit_en(1, 1 << C_AUTO); wait_apb(20); drx.run = 1; end
      fpf = (ipm ? 64 : 256) * nslot;
      wait_m(fpf * (DEPTH * LINES / wpf + 3));
      n = 0; bad = 0; frp = 0; fr = 0; nread = DEPTH * LINES * 2 + first;
      for (int t = 0; n < nread && t < 4000; t++) begin
        rd32(U(1, R_STS), v);
        if (n == first) begin wait_m(fpf * 2); n = n; end                // a pause in the middle of a frame: a second overrun
        if (!v[1]) begin
          rd32(U(1, R_DATA), v);
          if (pack != 0) begin
            if (v[3:0] != ((n / LINES) % (en / 2)) * 2 * LINES + n % LINES || v[19:16] != (((n / LINES) % (en / 2)) * 2 + 1) * LINES + n % LINES) bad++;
          end else if (v[3:0] != n % wpf) bad++;
          fr = v[11:4];
          if (n % wpf == 0) begin if (fr <= frp) bad++; end else if (fr != frp) bad++;   // one frame stays together
          frp = fr; n++;
        end else wait_m(100);
      end
      check(n == nread, $sformatf("receive: %0d of %0d words read", n, nread));
      sb(1, 1'b1, bad == 0, $sformatf("receive fmt %0d slots %0d pack %0d master %0d first %0d: %0d of %0d words in a wrong place", fmt, nslot, pack, ipm, first, bad, n));
      drx.run = 0;
    end
  end
endtask
task automatic t_order();
  begin
    begin_test("TEST-025 slot order after an error", "F-01 BUG-008 INV-001 REQ-FUNC-012");
    for (int m = 0; m <= ((MASTER_EN != 0) ? 1 : 0); m++) begin
      if (TX_EN != 0) begin
        for (int i = 1; i <= 2 * LINES + 1; i++) order_tx(1, 2, 32'h3, 0, m[0], i);
        if (FMT_EXT_EN != 0) for (int i = 1; i <= 4 * LINES; i++) order_tx(5, 4, 32'hB, 0, m[0], i);
        if (FMT_EXT_EN != 0 && PACK_EN != 0) for (int i = 1; i <= 2 * LINES + 1; i++) order_tx(5, 4, 32'hF, 1, m[0], i);
      end
      if (RX_EN != 0) begin
        order_rx(1, 2, 32'h3, 0, m[0], 1);
        if (FMT_EXT_EN != 0) for (int i = 1; i <= 3; i++) order_rx(5, 4, 32'hB, 0, m[0], i);
        if (FMT_EXT_EN != 0 && PACK_EN != 0) order_rx(5, 4, 32'hF, 1, m[0], 1);
      end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-026 shared bus (F-02, BUG-002)
task automatic t_bus();
  int n0;
  begin
    begin_test("TEST-026 shared data line", "F-02 BUG-002 REQ-FUNC-011");
    if (TX_EN != 0 && TRI_EN != 0 && FMT_EXT_EN != 0) begin
      for (int pz = 0; pz < 2; pz++) for (int m = 0; m <= ((MASTER_EN != 0) ? 1 : 0); m++) begin
        feat_reset(1); dev_cfg(0, 5, 4, 16, 12, 0, 1, 0, 1, 32'h5);
        dtx.cap_en = 1; dtx.master = (m == 0); dtx.div = 2; dtx.hp_ps = 8 * TM_PS; dtx.oe_en = 1; dtx.oe_padz = (pz != 0);
        cfg_unit(0, 5, 4, 16, 12, 0, 0, 32'h5, 2, 0, 1, 0, 1, 4);
        for (int i = 0; i < 4 * LINES; i++) wr32(U(0, R_DATA), 32'hFFF);
        wait_m(50); n0 = n_sd_oe;
        if (m != 0) begin dtx.run = 1; unit_en(0, (1 << C_ROLE) | (1 << C_AUTO) | (1 << C_TRI) | (pz << C_PADZ)); end
        else begin
          unit_en(0, (1 << C_AUTO) | (1 << C_TRI) | (pz << C_PADZ)); wait_m(500);
          check(n_sd_oe == n0, "slave without a clock: the data line is released");
          dtx.run = 1;
        end
        wait_m((m ? 256 : 1024) * 5);
        check(dtx.oe_hit > 200 && dtx.oe_bad == 0, $sformatf("padz %0d master %0d: output enable wrong in %0d of %0d bits", pz, m, dtx.oe_bad, dtx.oe_hit));
        dtx.run = 0; dtx.oe_en = 0;
      end
      if (MASTER_EN != 0) begin                                          // error state: the line is released
        feat_reset(1);
        cfg_unit(0, 5, 4, 16, 16, 0, 0, 32'h1, 2, 0, 1, 0, 1, 4);
        for (int i = 0; i < LINES; i++) wr32(U(0, R_DATA), 32'h5555);
        unit_en(0, (1 << C_ROLE) | (1 << C_TRI));
        wait_m(256 * 4); n0 = n_sd_oe; wait_m(1000);
        check(n_sd_oe == n0, $sformatf("error state: enable high in %0d of 1000 cycles", n_sd_oe - n0));
      end
      if (MASTER_EN != 0 && ONDEM_EN != 0) begin                         // on-demand master without data
        feat_reset(1);
        cfg_unit(0, 5, 4, 16, 16, 0, 0, 32'h1, 2, 0, 1, 0, 1, 4);
        unit_en(0, (1 << C_ROLE) | (1 << C_TRI) | (1 << C_ONDEM));
        wait_m(256); n0 = n_sd_oe; wait_m(1000);
        check(n_sd_oe == n0, $sformatf("waiting on demand: enable high in %0d of 1000 cycles", n_sd_oe - n0));
      end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-027 frame larger than the FIFO (BUG-003)
task automatic t_large();
  int w, nw, bad; logic [31:0] v;
  begin
    begin_test("TEST-027 frame larger than the FIFO", "BUG-003 REQ-FUNC-014 REQ-FUNC-019");
    if (FMT_EXT_EN != 0 && MAX_SLOTS == 32 && MASTER_EN != 0) begin
      for (int md = 0; md < 2; md++) if (md == 0 || ONDEM_EN != 0) begin // 0: auto restart, 1: on demand
        nw = 32 * LINES * 2;
        if (TX_EN != 0) begin
          feat_reset(1); dev_cfg(0, 5, 32, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF);
          dtx.cap_en = 1; dtx.div = 8;
          cfg_unit(0, 5, 32, 16, 16, 0, 0, 32'hFFFFFFFF, 8, 0, 1, 0, 1, 4);
          for (int i = 0; i < nw; i++) words[i] = {16'h0, tagv(i, i % 16)};
          dtx.run = 1; w = 0;
          if (md == 0) begin unit_en(0, (1 << C_ROLE) | (1 << C_AUTO)); wait_m(9000); end   // the unit starves first
          else unit_en(0, (1 << C_ROLE) | (1 << C_ONDEM));
          for (int t = 0; w < nw && t < 6000; t++) begin rd32(U(0, R_STS), v); if (!v[2]) begin wr32(U(0, R_DATA), words[w]); w++; end end
          check(w == nw, $sformatf("mode %0d: %0d of %0d words taken", md, w, nw));
          wait_m(16 * 16 * 32 * 4);
          w = 0; bad = 0;
          foreach (dtx.cap_val[i]) if (dtx.cap_val[i] != 0) begin
            if (dtx.cap_val[i][15:0] !== words[w][15:0] || (w / LINES) % 32 != dtx.cap_slot[i]) bad++;
            w++;
          end
          check(w == nw && bad == 0, $sformatf("mode %0d: %0d samples sent, %0d wrong", md, w, bad));
          dtx.run = 0;
        end
        if (RX_EN != 0) begin
          feat_reset(1); dev_cfg(1, 5, 32, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF);
          drx.src_en = 1; drx.div = 8;
          for (int i = 0; i < nw * 3; i++) drx.src_q.push_back({16'h0, tagv(i, i % 16)});
          cfg_unit(1, 5, 32, 16, 16, 0, 0, 32'hFFFFFFFF, 8, 0, 1, 0, 1, 4);
          drx.run = 1; w = 0; bad = 0;
          unit_en(1, (1 << C_ROLE) | ((md == 0) ? (1 << C_AUTO) : (1 << C_ONDEM)));
          for (int t = 0; w < nw && t < 9000; t++) begin
            rd32(U(1, R_STS), v);
            if (!v[1]) begin rd32(U(1, R_DATA), v); if (v[15:0] !== tagv(w, w % 16)) bad++; w++; end
          end
          check(w == nw && bad == 0, $sformatf("mode %0d: %0d of %0d words received, %0d wrong", md, w, nw, bad));
          drx.run = 0;
        end
      end
      // Steady streams with automatic restart, serviced at half of the FIFO: they work in version 1.0 and shall not be
      // broken by the whole-frame check.
      if (DEPTH <= 16 && TX_EN != 0) begin
        feat_reset(1); dev_cfg(0, 5, 32, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); dtx.cap_en = 1; dtx.div = 8;
        cfg_unit(0, 5, 32, 16, 16, 0, 0, 32'hFFFFFFFF, 8, 0, 1, 0, 1, 4); w = 0;
        for (int i = 0; i < DEPTH * LINES; i++) begin wr32(U(0, R_DATA), {16'h0, tagv(w, w % 16)}); w++; end
        dtx.run = 1; unit_en(0, (1 << C_ROLE) | (1 << C_AUTO));
        while (dtx.cap_val.size() < 5 * 32 * LINES) begin
          rd32(U(0, R_STS), v);
          if (v[27:16] <= DEPTH * LINES / 2) for (int k = 0; k < DEPTH * LINES / 4; k++) begin wr32(U(0, R_DATA), {16'h0, tagv(w, w % 16)}); w++; end
        end
        bad = 0; foreach (dtx.cap_val[i]) if (dtx.cap_val[i][15:0] !== tagv(i, i % 16)) bad++;
        rd32(R_IRAW, v); check(bad == 0 && !v[I_TXUND], $sformatf("steady transmit: %0d of %0d samples wrong, underrun %0d", bad, dtx.cap_val.size(), v[I_TXUND]));
        dtx.run = 0;
      end
      if (DEPTH <= 16 && RX_EN != 0) begin
        feat_reset(1); dev_cfg(1, 5, 32, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); drx.src_en = 1; drx.div = 8;
        for (int i = 0; i < 8 * 32 * LINES; i++) drx.src_q.push_back({16'h0, tagv(i, i % 16)});
        cfg_unit(1, 5, 32, 16, 16, 0, 0, 32'hFFFFFFFF, 8, 0, 1, 0, 1, 4);
        drx.run = 1; w = 0; bad = 0; unit_en(1, (1 << C_ROLE) | (1 << C_AUTO));
        for (int t = 0; w < 5 * 32 * LINES && t < 20000; t++) begin
          rd32(U(1, R_STS), v);
          if (v[27:16] >= DEPTH * LINES / 2) for (int k = 0; k < DEPTH * LINES / 4; k++) begin rd32(U(1, R_DATA), v); if (v[15:0] !== tagv(w, w % 16)) bad++; w++; end
        end
        rd32(R_IRAW, v); check(w >= 5 * 32 * LINES && bad == 0 && !v[I_RXOVR], $sformatf("steady receive: %0d words, %0d wrong, overrun %0d", w, bad, v[I_RXOVR]));
        drx.run = 0;
      end
      // An error in the middle of such a frame with automatic restart: the clocks keep running, and the unit takes frames
      // again only with a full (transmit) or empty (receive) FIFO, from the first slot. Frame period: 8192 cycles.
      if (DEPTH <= 16 && TX_EN != 0) begin
        feat_reset(1); dev_cfg(0, 5, 32, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); dtx.cap_en = 1; dtx.div = 8;
        cfg_unit(0, 5, 32, 16, 16, 0, 0, 32'hFFFFFFFF, 8, 0, 1, 0, 1, 4); w = 0;
        for (int i = 0; i < DEPTH * LINES; i++) begin wr32(U(0, R_DATA), {16'h0, tagv(w, w % 16)}); w++; end
        dtx.run = 1; unit_en(0, (1 << C_ROLE) | (1 << C_AUTO));
        wait_m(8192 * 3);
        rd32(R_IRAW, v); check(v[I_TXUND], "transmit: underrun inside a large frame");
        for (int i = 0; i < DEPTH * LINES / 2; i++) begin wr32(U(0, R_DATA), {16'h0, tagv(w, w % 16)}); w++; end
        wait_m(8192 * 2);
        rd32(U(0, R_STS), v); check(v[27:16] == DEPTH * LINES / 2, $sformatf("transmit: a half full FIFO is not used after the error (level %0d)", v[27:16]));
        for (int i = 0; i < DEPTH * LINES / 2; i++) begin wr32(U(0, R_DATA), {16'h0, tagv(w, w % 16)}); w++; end
        wait_m(8192 * 3);
        nw = 0; bad = 0;
        foreach (dtx.cap_val[i]) if (dtx.cap_val[i] != 0) begin
          if (dtx.cap_val[i][15:0] !== tagv(nw, nw % 16) || (nw / LINES) % DEPTH != dtx.cap_slot[i]) bad++;
          nw++;
        end
        check(nw == w && bad == 0, $sformatf("transmit: %0d of %0d samples sent, %0d wrong or in a wrong slot", nw, w, bad));
        check(wst[0].size() >= 7 && off_grid(0, 8192) == 0, $sformatf("transmit: %0d frame starts, %0d off the grid", wst[0].size(), off_grid(0, 8192)));
        dtx.run = 0;
      end
      if (DEPTH <= 16 && RX_EN != 0) begin
        int k0;
        feat_reset(1); dev_cfg(1, 5, 32, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); drx.src_en = 1; drx.div = 8;
        for (int i = 0; i < 14 * 32 * LINES; i++) drx.src_q.push_back({16'h0, tagv(i, i % 16)});
        cfg_unit(1, 5, 32, 16, 16, 0, 0, 32'hFFFFFFFF, 8, 0, 1, 0, 1, 4);
        drx.run = 1; bad = 0; unit_en(1, (1 << C_ROLE) | (1 << C_AUTO));
        wait_m(8192 * 3);
        rd32(R_IRAW, v); check(v[I_RXOVR], "receive: overrun inside a large frame");
        for (int i = 0; i < DEPTH * LINES / 2; i++) begin rd32(U(1, R_DATA), v); if (v[15:0] !== tagv(i, i % 16)) bad++; end
        wait_m(8192 * 2);
        rd32(U(1, R_STS), v); check(v[27:16] == DEPTH * LINES / 2, $sformatf("receive: a FIFO that is not empty is not used after the error (level %0d)", v[27:16]));
        for (int i = DEPTH * LINES / 2; i < DEPTH * LINES; i++) begin rd32(U(1, R_DATA), v); if (v[15:0] !== tagv(i, i % 16)) bad++; end
        wait_m(8192 * 3);
        rd32(U(1, R_DATA), v); k0 = v[15:4] - 1;
        for (int i = 1; i < DEPTH * LINES; i++) begin rd32(U(1, R_DATA), v); if (v[15:0] !== tagv(k0 + i, (k0 + i) % 16)) bad++; end
        check(bad == 0 && k0 > 0 && k0 % (32 * LINES) == 0, $sformatf("receive: %0d words wrong, the first word after the error is sample %0d of its frame", bad, k0 % (32 * LINES)));
        check(wst[1].size() >= 7 && off_grid(1, 8192) == 0, $sformatf("receive: %0d frame starts, %0d off the grid", wst[1].size(), off_grid(1, 8192)));
        drx.run = 0;
      end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-047 slave, auto restart, frame larger than the FIFO
// The slave counterpart of the last part of TEST-027 (injected bug M18): after the error the unit takes frames again by
// itself, from the first slot, when the FIFO is full (transmit) or empty (receive).
task automatic t_large_slave();
  int w, nw, bad, k0; logic [31:0] v;
  begin
    begin_test("TEST-047 slave with automatic restart: error inside a frame larger than the FIFO", "REQ-FUNC-014 REQ-FUNC-015");
    if (FMT_EXT_EN != 0 && MAX_SLOTS == 32 && DEPTH <= 16) begin
      if (TX_EN != 0) begin
        feat_reset(1); dev_cfg(0, 5, 32, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); dtx.cap_en = 1; dtx.master = 1; dtx.hp_ps = 8 * TM_PS;
        cfg_unit(0, 5, 32, 16, 16, 0, 0, 32'hFFFFFFFF, 8, 0, 1, 0, 1, 4); w = 0;
        for (int i = 0; i < DEPTH * LINES; i++) begin wr32(U(0, R_DATA), {16'h0, tagv(w, w % 16)}); w++; end
        unit_en(0, 1 << C_AUTO); wait_apb(20); dtx.run = 1;
        wait_m(8192 * 3);
        rd32(R_IRAW, v); check(v[I_TXUND], "slave transmit: underrun inside a large frame");
        for (int i = 0; i < DEPTH * LINES; i++) begin wr32(U(0, R_DATA), {16'h0, tagv(w, w % 16)}); w++; end
        wait_m(8192 * 3); nw = 0; bad = 0;
        foreach (dtx.cap_val[i]) if (dtx.cap_val[i] != 0) begin
          if (dtx.cap_val[i][15:0] !== tagv(nw, nw % 16) || (nw / LINES) % DEPTH != dtx.cap_slot[i]) bad++;
          nw++;
        end
        check(nw == w && bad == 0, $sformatf("slave transmit: %0d of %0d samples sent, %0d wrong or in a wrong slot", nw, w, bad));
        unit_dis(0); dtx.run = 0;
      end
      if (RX_EN != 0) begin
        feat_reset(1); dev_cfg(1, 5, 32, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); drx.src_en = 1; drx.master = 1; drx.hp_ps = 8 * TM_PS;
        for (int i = 0; i < 14 * 32 * LINES; i++) drx.src_q.push_back({16'h0, tagv(i, i % 16)});
        cfg_unit(1, 5, 32, 16, 16, 0, 0, 32'hFFFFFFFF, 8, 0, 1, 0, 1, 4); bad = 0;
        unit_en(1, 1 << C_AUTO); wait_apb(20); drx.run = 1;
        wait_m(8192 * 3);
        rd32(R_IRAW, v); check(v[I_RXOVR], "slave receive: overrun inside a large frame");
        for (int i = 0; i < DEPTH * LINES; i++) begin rd32(U(1, R_DATA), v); if (v[15:0] !== tagv(i, i % 16)) bad++; end
        wait_m(8192 * 3);
        rd32(U(1, R_STS), v); check(v[27:16] == DEPTH * LINES, $sformatf("slave receive: the unit receives again by itself (level %0d)", v[27:16]));
        rd32(U(1, R_DATA), v); k0 = v[15:4] - 1;
        for (int i = 1; i < DEPTH * LINES; i++) begin rd32(U(1, R_DATA), v); if (v[15:0] !== tagv(k0 + i, (k0 + i) % 16)) bad++; end
        check(bad == 0 && k0 > 0 && k0 % (32 * LINES) == 0, $sformatf("slave receive: %0d words wrong, first word is sample %0d of its frame", bad, k0 % (32 * LINES)));
        unit_dis(1); drx.run = 0;
      end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-048 reset control in scan mode (DEC-032)
// NO_SCAN (macro): the design has no scan mode input (version 1.1 at 0755517).
task automatic t_scan_rst();
  logic [31:0] v; bit ok_a, ok_m;
  begin
    begin_test("TEST-048 reset control in scan mode", "REQ-DFT-001 REQ-DFT-002 REQ-RESET-001");
`ifndef NO_SCAN
    // function mode: assertion at once, release only after clock edges
    hw_reset();
    @(posedge clk_apb); #1 rst_n_apb = 0; #1;
    check(dut.w_rst_n_apb === 1'b0 && dut.w_rst_n_mclk === 1'b1, "function mode: the APB reset asserts at once, the other domain keeps running");
    wait_apb(3); #1 rst_n_apb = 1; #1;
    check(dut.w_rst_n_apb === 1'b0, "function mode: the APB reset is not released without a clock edge");
    wait_apb(8); #1; check(dut.w_rst_n_apb === 1'b1, "function mode: the APB reset is released after clock edges");
    @(posedge clk_mclk); #1 rst_n_mclk = 0; #1;
    check(dut.w_rst_n_mclk === 1'b0 && dut.w_rst_n_apb === 1'b1, "function mode: the master reset asserts at once, the other domain keeps running");
    wait_m(3); #1 rst_n_mclk = 1; #1;
    check(dut.w_rst_n_mclk === 1'b0, "function mode: the master reset is not released without a clock edge");
    wait_m(8); #1; check(dut.w_rst_n_mclk === 1'b1, "function mode: the master reset is released after clock edges");
    // scan mode: each internal reset follows its own pin, without a clock edge in both directions
    hw_reset(); ok_a = 1; ok_m = 1;
    scan_mode = 1; #1;
    check(dut.w_rst_n_apb === 1'b1 && dut.w_rst_n_mclk === 1'b1, "entry to scan mode with the reset pins high gives no reset");
    for (int i = 0; i < 20; i++) begin
      @(posedge clk_apb); #1 rst_n_apb = 0; #1 ok_a &= (dut.w_rst_n_apb === 1'b0) && (dut.w_rst_n_mclk === 1'b1);
      #1 rst_n_apb = 1; #1 ok_a &= (dut.w_rst_n_apb === 1'b1) && (dut.w_rst_n_mclk === 1'b1);
      @(posedge clk_mclk); #1 rst_n_mclk = 0; #1 ok_m &= (dut.w_rst_n_mclk === 1'b0) && (dut.w_rst_n_apb === 1'b1);
      #1 rst_n_mclk = 1; #1 ok_m &= (dut.w_rst_n_mclk === 1'b1) && (dut.w_rst_n_apb === 1'b1);
    end
    check(ok_a, "scan mode: the APB reset follows its pin only, with no clock edge");
    check(ok_m, "scan mode: the master reset follows its pin only, with no clock edge");
    // the reset pin really resets the flops in scan mode
    wr32(R_IEN, 32'h1); rd32(R_IEN, v); check(v == 32'h1, "a register holds its value in scan mode with the reset pins high");
    @(posedge clk_apb); #1 rst_n_apb = 0; #2 rst_n_apb = 1; wait_apb(2);
    rd32(R_IEN, v); check(v == 32'h0, "the reset pin clears a register in scan mode");
    scan_mode = 0; hw_reset();
    rd32(R_VERSION, v); check(v == EXP_VERSION, "function mode works after scan mode and a reset");
`endif
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-049 level and DMA request right after a transfer (DEC-033)
// The level must contain every write and read of the APB side at once, so the DMA handshake never sees an old level.
task automatic t_level_fresh();
  logic [31:0] v; int bad, neg, n, tot; bit re;
  begin
    begin_test("TEST-049 level and DMA request right after a transfer", "REQ-FUNC-016 REQ-FUNC-028 INV-006");
    tot = DEPTH * LINES;
    if (TX_EN != 0) begin
      hw_reset(); bad = 0;
      cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, 2, 0, 1, 0, 1, 1);
      for (int i = 1; i <= tot; i++) begin
        wr32(U(0, R_DATA), i); rd32(U(0, R_STS), v);
        if (v[27:16] != i || v[1] != 0 || v[2] != (i == tot)) bad++;
      end
      check(bad == 0, $sformatf("transmit: %0d wrong level or flag values right after a write", bad));
      flush_unit(0); rd32(U(0, R_STS), v); check(v[27:16] == 0 && v[1], "transmit: level 0 when the flush has finished");
      wr32(U(0, R_DATA), 1); rd32(U(0, R_STS), v); check(v[27:16] == 1, "transmit: level 1 after the first write behind a flush");
      if (DMA_EN != 0) for (int d = 0; d < 6; d++) begin
        // two words lift the level above the watermark of 1; the acknowledge falls d cycles after the last write
        hw_reset(); wr32(U(0, R_FIFO), 1); dma_en_tx = 1; wr32(U(0, R_CTRL), 1 << C_DMA); wait_apb(8);
        check(dma_tx_req, "transmit: request at level 0");
        wr32(U(0, R_DATA), 1); #1 dma_tx_ack = 1; wait_apb(3); wr32(U(0, R_DATA), 2);
        if (d > 0) wait_apb(d);
        #1 dma_tx_ack = 0; re = 0;
        repeat (24) begin @(posedge clk_apb); #1 re |= dma_tx_req; end
        check(!re, $sformatf("transmit: no second request, acknowledge low %0d cycles after the last write", d));
        dma_en_tx = 0; wr32(U(0, R_CTRL), 0); wait_apb(4);
      end
      if (DMA_EN != 0) begin
        // the write of the last free word is in the level when the acknowledge falls: single shows no free word
        hw_reset(); cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, 2, 0, 1, 0, 1, 1);
        dma_en_tx = 1; wr32(U(0, R_CTRL), 1 << C_DMA); wait_apb(8);
        for (int i = 1; i < tot; i++) wr32(U(0, R_DATA), i);
        wait_apb(4); check(dma_tx_single, "transmit: single high with one free word");
        #1 dma_tx_ack = 1; wait_apb(3); wr32(U(0, R_DATA), tot); dma_tx_ack = 0; re = 0;
        repeat (8) begin @(posedge clk_apb); #1 re |= dma_tx_single; end
        check(!re, "transmit: no single after the write of the last free word");
        dma_en_tx = 0; wr32(U(0, R_CTRL), 0); wait_apb(4);
      end
    end
    if (RX_EN != 0) begin
      for (int d = 0; d < 6; d++) begin
        hw_reset(); dev_cfg(1, 1, 2, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF);
        drx.src_en = 1; drx.master = 1; drx.hp_ps = 16 * TM_PS;
        for (int i = 0; i < 4 * tot; i++) drx.src_q.push_back(32'h100 + i);
        cfg_unit(1, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, 2, 0, 1, 0, 1, 2);
        unit_en(1, 0); wait_apb(20); drx.run = 1; n = 0; v = 0;
        while (v[27:16] < 2 * LINES && n < 2000) begin wait_m(50); rd32(U(1, R_STS), v); n++; end
        unit_dis(1); drx.run = 0; wait_apb(20); rd32(U(1, R_STS), v); n = v[27:16]; bad = 0;
        check(n >= 2, $sformatf("receive: %0d words received", n));
        if (DMA_EN != 0) begin dma_en_rx = 1; wr32(U(1, R_CTRL), 1 << C_DMA); wait_apb(8); check(dma_rx_req, "receive: request at or above the watermark"); end
        while (n > 1) begin
          if (n == 2 && DMA_EN != 0) begin #1 dma_rx_ack = 1; wait_apb(3); end
          rd32(U(1, R_DATA), v); n--;
          if (n > 1) begin rd32(U(1, R_STS), v); if (v[27:16] != n) bad++; end
        end
        if (d > 0) wait_apb(d);
        #1 dma_rx_ack = 0; re = 0;
        repeat (24) begin @(posedge clk_apb); #1 re |= dma_rx_req; end
        check(bad == 0, $sformatf("receive: %0d wrong level values right after a read", bad));
        check(!re, $sformatf("receive: no second request, acknowledge low %0d cycles after the last read", d));
        if (DMA_EN != 0) begin
          check(dma_rx_single, "receive: single high with one word left");
          rd32(U(1, R_DATA), v); re = dma_rx_single;                     // read by software, acknowledge low
          repeat (8) begin @(posedge clk_apb); #1 re |= dma_rx_single; end
          check(!re, "receive: single low when the read of the last word has ended");
        end
        dma_en_rx = 0; wr32(U(1, R_CTRL), 0); wait_apb(4);
      end
      // reads that do not look at the flags: the level never shows a count that cannot exist
      hw_reset(); dev_cfg(1, 1, 2, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); neg = 0;
      drx.src_en = 1; drx.master = 1; drx.hp_ps = 8 * TM_PS;
      for (int i = 0; i < 400; i++) drx.src_q.push_back(32'h100 + i);
      // watermark above every level of this loop: a level that wraps below 0 sets the watermark cause, which stays set
      cfg_unit(1, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, 2, 0, 1, 0, 1, 3 * LINES); wait_apb(4); wr32(R_IRAW, 32'h8);
      unit_en(1, 0); wait_apb(20); drx.run = 1;
      fork
        repeat (1500) rd32(U(1, R_DATA), v);
        repeat (3000) begin @(posedge clk_apb); #1 if (dut.w_rx_level > 2 * LINES) neg++; end
      join
      check(neg == 0, $sformatf("receive: level out of range in %0d cycles while words are read without a check", neg));
      rd32(R_IRAW, v); check(!v[3], "receive: no watermark cause while the level stays below the watermark");
      unit_dis(1); drx.run = 0;
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-028 mute (F-03)
task automatic t_mute();
  int w, k, z, edges, bad; bit inz; logic [31:0] v;
  begin
    begin_test("TEST-028 mute", "F-03");
    if (TX_EN != 0 && AUD_EN != 0) begin
      for (int s = 0; s < 4; s++) begin                                  // four positions of the change inside the frame
        feat_reset(0); dev_cfg(0, 1, 2, 16, 16, 0, 1, 0, 1, 32'h3);
        dtx.cap_en = 1; dtx.master = 1; dtx.hp_ps = 8 * TM_PS;
        cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
        for (int i = 0; i < 40 * LINES; i++) words[i] = {16'h0, tagv(i, i % 16)};
        w = 0;
        for (int i = 0; i < 4 * LINES; i++) begin wr32(U(0, R_DATA), words[w]); w++; end
        unit_en(0, 0); wait_apb(20); dtx.run = 1;
        inz = 0; edges = 0;
        while (w < 40 * LINES || edges < 2) begin
          rd32(U(0, R_STS), v);
          if (!v[2] && w < 40 * LINES) begin wr32(U(0, R_DATA), words[w]); w++; end
          if (edges == 0 && dtx.gt >= 32 * 4 + 5 + 9 * s) begin edges = 1; wr32(U(0, R_CTRL), 32'h1 | (1 << C_MUTE)); end
          if (edges == 1 && dtx.gt >= 32 * 9 + 5 + 9 * s) begin edges = 2; wr32(U(0, R_CTRL), 32'h1); end
        end
        rd32(R_IRAW, v); check(!v[I_TXUND], "no underrun during the mute");
        while (dtx.gt < 32 * 21 + 8) wait_m(50);
        k = 0; z = 0; bad = 0; inz = 0; edges = 0;
        foreach (dtx.cap_val[i]) if (k < 40 * LINES) begin
          if (dtx.cap_val[i] == 0) begin
            z++; if (!inz) begin edges++; if (dtx.cap_slot[i] != 0 || dtx.cap_line[i] != 0) bad++; end inz = 1;
          end else begin
            if (dtx.cap_val[i][15:0] !== words[k][15:0]) bad++;
            if (inz && (dtx.cap_slot[i] != 0 || dtx.cap_line[i] != 0)) bad++; inz = 0;
          end
          k++;                                                           // a muted sample takes its word
        end
        check(bad == 0 && edges == 1, $sformatf("position %0d: %0d errors, %0d mute periods", s, bad, edges));
        check(z == 5 * 2 * LINES, $sformatf("position %0d: %0d zero samples, five frames expected", s, z));
        dtx.run = 0;
      end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-029 silence detector (F-03)
task automatic t_silence();
  localparam int NF [0:3] = '{1, 2, 3, 7};
  int f, nb; logic [31:0] v;
  begin
    begin_test("TEST-029 silence detector", "F-03");
    if (RX_EN != 0 && AUD_EN != 0) begin
      foreach (NF[n]) for (int mk = 1; mk <= 3; mk += 2) begin           // mask 1: slot 1 carries garbage that must not count
        int en;
        en = popc(mk, 2); nb = 32;
        feat_reset(0); dev_cfg(1, 1, 2, 16, 16, 0, 1, 0, 1, mk);
        drx.src_en = 1; drx.master = 1; drx.hp_ps = 6 * TM_PS;
        cfg_unit(1, 1, 2, 16, 16, 0, 0, mk, 2, 0, 1, 0, 1, 4);
        wr32(U(1, R_SIL), NF[n]);
        for (int r = 0; r < 3; r++) begin                                // a one in the last bit of the last line, then NF-1 zero frames
          for (int i = 0; i < en * LINES; i++) drx.src_q.push_back(i == en * LINES - 1 ? 32'h1 : 32'h0);
          for (int i = 0; i < (NF[n] - 1) * en * LINES; i++) drx.src_q.push_back(0);
        end
        for (int i = 0; i < en * LINES; i++) drx.src_q.push_back(i == en * LINES - 1 ? 32'h1 : 32'h0);
        unit_en(1, 1 << C_AUTO); wait_apb(20); drx.run = 1;
        for (int e = 0; e < 2; e++) begin
          while (drx.src_q.size() > 0) wait_m(20);
          f = drx.gt / nb;                                               // number of the last nonzero frame
          while (drx.gt < (f + NF[n]) * nb + nb / 2) wait_m(10);
          rd32(R_IRAW, v); check(!v[I_SIL], $sformatf("n %0d mask %0d event %0d: no cause after %0d zero frames", NF[n], mk, e, NF[n] - 1));
          while (drx.gt < (f + NF[n] + 1) * nb + nb / 2) wait_m(10);
          rd32(R_IRAW, v); check(v[I_SIL], $sformatf("n %0d mask %0d event %0d: cause after %0d zero frames", NF[n], mk, e, NF[n]));
          wr32(R_IRAW, 32'h1FF);
          while (drx.gt < (f + 3 * NF[n] + 3) * nb) wait_m(10);
          rd32(R_IRAW, v); check(!v[I_SIL], "one cause per silence");
          while (drx.gt % nb < 18 || drx.gt % nb > 26) wait_m(1);         // the next sample is slot 0 of a frame
          for (int i = 0; i < en * LINES; i++) drx.src_q.push_back(i == 0 ? 32'h8000 : 32'h0);
        end
        drx.run = 0;
      end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-030 mono (F-04)
task automatic mono_case(input int fmt, input int nslot, input logic [31:0] mask, input int pack, input bit ipm);
  int en, nf, bad, k; logic [31:0] v;
  begin
    en = popc(mask, nslot); nf = (DEPTH < 4) ? DEPTH : 4;
    if (TX_EN != 0) begin
      feat_reset(fmt == 1 ? 0 : 1); dev_cfg(0, fmt, nslot, 16, 16, 0, 1, 0, 1, mask);
      dtx.cap_en = 1; dtx.master = !ipm; dtx.div = 2; dtx.hp_ps = 8 * TM_PS;
      cfg_unit(0, fmt, nslot, 16, 16, 0, pack, mask, 2, 0, 1, 0, 1, 4);
      for (int i = 0; i < nf * LINES; i++) begin words[i] = {16'hDEAD, tagv(i, 5)}; wr32(U(0, R_DATA), words[i]); end
      if (ipm) begin dtx.run = 1; unit_en(0, (1 << C_ROLE) | (1 << C_MONO) | (1 << C_AUTO)); end
      else begin unit_en(0, (1 << C_MONO) | (1 << C_AUTO)); wait_apb(20); dtx.run = 1; end
      wait_m((ipm ? 64 : 256) * nslot * (nf + 3));
      bad = 0; k = 0;
      foreach (dtx.cap_val[i]) if (i < nf * en * LINES) begin
        if (dtx.cap_val[i][15:0] !== words[(i / (en * LINES)) * LINES + i % LINES][15:0]) bad++;
        k++;
      end else if (dtx.cap_val[i] != 0) bad++;
      check(k == nf * en * LINES && bad == 0, $sformatf("transmit slots %0d mask %h pack %0d master %0d: %0d samples, %0d wrong", nslot, mask, pack, ipm, k, bad));
      dtx.run = 0;
    end
    if (RX_EN != 0) begin
      feat_reset(fmt == 1 ? 0 : 1); dev_cfg(1, fmt, nslot, 16, 16, 0, 1, 0, 1, mask);
      drx.src_en = 1; drx.master = !ipm; drx.div = 2; drx.hp_ps = 8 * TM_PS;
      for (int i = 0; i < (nf + 4) * en * LINES; i++) begin samp[i] = {16'h0, tagv(i, 9)}; drx.src_q.push_back(samp[i]); end
      cfg_unit(1, fmt, nslot, 16, 16, 0, pack, mask, 2, 0, 1, 0, 1, 4);
      if (ipm) begin drx.run = 1; unit_en(1, (1 << C_ROLE) | (1 << C_MONO)); end
      else begin unit_en(1, 1 << C_MONO); wait_apb(20); drx.run = 1; end
      k = 0;
      while (drx.src_q.size() > 4 * en * LINES && k < 2000) begin wait_m(50); k++; end
      rd32(U(1, R_STS), v);
      check(v[27:16] >= (nf - 1) * LINES && v[27:16] <= nf * LINES, $sformatf("receive level %0d: one word per line and frame", v[27:16]));
      wait_m((ipm ? 64 : 256) * nslot);
      bad = 0;
      for (int i = 0; i < nf * LINES; i++) begin rd32(U(1, R_DATA), v); if (v !== samp[(i / LINES) * en * LINES + i % LINES]) bad++; end
      check(bad == 0, $sformatf("receive slots %0d mask %h pack %0d master %0d: %0d words wrong", nslot, mask, pack, ipm, bad));
      drx.run = 0;
    end
  end
endtask
task automatic t_mono();
  begin
    begin_test("TEST-030 mono", "F-04");
    if (AUD_EN != 0) for (int m = 0; m <= ((MASTER_EN != 0) ? 1 : 0); m++) for (int p = 0; p <= ((PACK_EN != 0) ? 1 : 0); p++) begin
      mono_case(1, 2, 32'h3, p, m[0]);
      mono_case(1, 2, 32'h2, p, m[0]);
      if (FMT_EXT_EN != 0) begin mono_case(5, 4, 32'hD, p, m[0]); mono_case(5, 4, 32'hF, p, m[0]); end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-031 sign extension (F-05)
function automatic logic [31:0] sxt(input logic [31:0] s, input int dw, input int w);
  logic [31:0] r;
  begin r = s; for (int i = dw; i < w; i++) r[i] = s[dw - 1]; for (int i = w; i < 32; i++) r[i] = 1'b0; sxt = r; end
endfunction
task automatic t_sext();
  localparam int DW [0:6] = '{8, 12, 16, 20, 24, 31, 32};
  int bad, nw; logic [31:0] v, e;
  begin
    begin_test("TEST-031 sign extension", "F-05 REQ-FUNC-010");
    if (RX_EN != 0 && AUD_EN != 0) begin
      foreach (DW[d]) for (int p = 0; p <= ((PACK_EN != 0 && DW[d] <= 16) ? 1 : 0); p++) for (int al = 0; al < 2; al++) begin
        feat_reset(0); dev_cfg(1, 1, 2, 32, DW[d], 0, 1, 0, 1, 32'h3);
        drx.src_en = 1; drx.master = 1; drx.hp_ps = 5 * TM_PS;
        cfg_unit(1, 1, 2, 32, DW[d], al, p, 32'h3, 2, 0, 1, 0, 1, 4);
        nw = DEPTH * LINES; if (nw > 8 * LINES) nw = 8 * LINES;
        for (int i = 0; i < nw * 2 + 8 * LINES; i++) begin
          samp[i] = rnd32() & dmk(DW[d]);
          samp[i][DW[d] - 1] = (i / LINES + i / (2 * LINES)) % 2;                // both signs in both slots
          drx.src_q.push_back(samp[i]);
        end
        unit_en(1, 1 << C_SEXT); wait_apb(20); drx.run = 1;
        v = 0; while (v[27:16] < nw) begin wait_m(100); rd32(U(1, R_STS), v); end
        bad = 0;
        for (int i = 0; i < nw; i++) begin
          rd32(U(1, R_DATA), v);
          if (p != 0) begin
            int a; a = (i / LINES) * 2 * LINES + i % LINES;
            e = al ? exp_rx(samp[a], samp[a + LINES], 1, 1, DW[d]) : (sxt(samp[a + LINES], DW[d], 16) << 16) | sxt(samp[a], DW[d], 16);
          end else e = al ? exp_rx(samp[i], 0, 1, 0, DW[d]) : sxt(samp[i], DW[d], 32);
          if (v !== e) begin bad++; if (bad == 1) $display("   width %0d pack %0d align %0d: got %h expected %h", DW[d], p, al, v, e); end
        end
        check(bad == 0, $sformatf("width %0d pack %0d align %0d: %0d of %0d words wrong", DW[d], p, al, bad, nw));
        drx.run = 0;
      end
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-032 line enables (F-06)
task automatic t_line();
  int nl, cap, bad, nw, k; logic [31:0] v; int ln [0:3];
  begin
    begin_test("TEST-032 data line enables", "F-06 REQ-FUNC-012 REQ-FUNC-013 REQ-FUNC-030");
    if (LINE_EN != 0) for (int mk = 0; mk < 16; mk++) begin
      nl = 0; for (int l = 0; l < LINES; l++) if (mk[l]) begin ln[nl] = l; nl++; end
      cap = nl * DEPTH;
      if (TX_EN != 0) begin
        feat_reset(0);
        for (int i = 0; i < 3; i++) wr32(U(0, R_DATA), 32'h77);
        rd32(U(0, R_STS), v); check(v[27:16] == 3, "three words before the line write");
        wr32(U(0, R_LINE), mk); rd32(U(0, R_STS), v); check(v[27:16] == 0, "level 0 at once after a line write");
        wait_busy(0, 0); rd32(U(0, R_STS), v); check(v[27:16] == 0 && v[1] && !v[0], $sformatf("line write flushes (status %h)", v));
        wr32(R_IRAW, 32'h1FF);
        for (int i = 0; i < cap; i++) begin
          if (i == cap - 1) begin rd32(U(0, R_STS), v); check(!v[2], "not full one word below the capacity"); end
          wr32(U(0, R_DATA), {16'h0, tagv(i, 3)});
        end
        rd32(U(0, R_STS), v); check(v[27:16] == cap && (nl == 0 || v[2]), $sformatf("mask %h: level %0d capacity %0d full %0d", mk, v[27:16], cap, v[2]));
        if (nl != 0) begin wr32(U(0, R_DATA), 32'hBAD); rd32(R_IRAW, v); check(v[I_TXOVR], "one more word is an overrun"); end
        dev_cfg(0, 1, 2, 16, 16, 0, 1, 0, 1, 32'h3); dtx.cap_en = 1; dtx.master = 1; dtx.hp_ps = 5 * TM_PS;
        cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
        unit_en(0, 1 << C_AUTO); wait_apb(20); dtx.run = 1;
        wait_m(320 * 6);
        bad = 0; k = 0; nw = (DEPTH < 8) ? 2 : 4;                        // frames that are compared
        foreach (dtx.cap_val[i]) if (i < nw * 2 * LINES) begin
          if (!mk[dtx.cap_line[i]]) begin if (dtx.cap_val[i] != 0) bad++; end
          else begin if (dtx.cap_val[i][15:0] !== tagv(k, 3)) bad++; k++; end
        end
        sb(1, 1'b1, bad == 0 && k == nw * 2 * nl, $sformatf("transmit mask %h: %0d samples, %0d wrong", mk, k, bad));
        dtx.run = 0;
      end
      if (RX_EN != 0) begin
        feat_reset(0); wr32(U(1, R_LINE), mk); wait_busy(1, 0);
        dev_cfg(1, 1, 2, 16, 16, 0, 1, 0, 1, 32'h3); drx.src_en = 1; drx.master = 1; drx.hp_ps = 5 * TM_PS;
        for (int i = 0; i < 1024; i++) begin samp[i] = {16'h0, tagv(i, i % LINES)}; drx.src_q.push_back(samp[i]); end
        cfg_unit(1, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
        unit_en(1, 1 << C_AUTO); wait_apb(20); drx.run = 1;
        wait_m(320 * (((nl == 0) ? 2 : DEPTH / 2) + 2));
        rd32(U(1, R_STS), v); check(v[27:16] == cap && (nl == 0 || v[2]), $sformatf("receive mask %h: level %0d capacity %0d full %0d", mk, v[27:16], cap, v[2]));
        rd32(R_IRAW, v); check(v[I_RXOVR] == (nl != 0), "overrun only with an enabled line");
        bad = 0;
        for (int i = 0; i < cap; i++) begin rd32(U(1, R_DATA), v); if (v !== samp[(i / nl) * LINES + ln[i % nl]]) bad++; end
        sb(1, 1'b1, bad == 0, $sformatf("receive mask %h: %0d of %0d words wrong", mk, bad, cap));
        drx.run = 0;
      end
    end
    end_test();
  end
endtask

/* ---------------------------------------------------------------- TEST-033 loopback (F-07)
Priority 3. Purpose: the receiver gets the words of the transmitter inside the IP, whatever the level of the serial input pins is.
Requirements: REQ-FUNC-003, REQ-FUNC-009, REQ-FUNC-011, REQ-FUNC-012, REQ-FUNC-019, REQ-FUNC-039; BUG-009 and BUG-013 inside the IP.
Configuration: both units, PARA_I2S_MASTER_EN = 1, PARA_I2S_LPBK_EN = 1. Software flow: reset, configure both units, set the
loopback bit, fill the transmit FIFO, enable the receiver, enable the transmitter, poll the level, read the words.
Stimulus: case 0 I2S, 1 I2S with inverted clock, 2 TDM with 4 slots, 3 receive width 12 of 16, 4 TDM with slot masks; dividers 1 to 8
(cases 3 and 4: 1 and 2); all four levels of the bit clock and frame sync pins; random words.
Checks per case: L33-1 the number of words, L33-2 the words of the predictor (REQ-FUNC-003, 009, 011, 012), L33-3 no serial pin is driven
(REQ-FUNC-039), L33-4 no sync error before the transmitter runs empty (it then stops: auto restart is off) (REQ-FUNC-022), L33-5 the first frame arrives (REQ-FUNC-001), L33-6 extra: sent and received words are equal
(cases without masks and with equal widths). Deadline: 40,000 master clock cycles per case.
Oracle: lpbk_predict (MDL-02), qualified by tb_i2s_dev_qual.sv. Defects: M52 to M54 and the loopback bugs of group L.
Replay: verificationbuild.sh l --group=L ; Vtb_i2s +TEST=T033 +SEED=1. Waveform: WF-019 shows the same function. */
task automatic t_lpbk();
  int nw, ne, bad, n0, n1, fmt, sl, dr, eq, se; int c [1:6]; logic [31:0] v, st, mt, mr; logic [31:0] txq [$], exq [$];
  begin
    begin_test("TEST-033 internal loopback", "F-07 BUG-009 BUG-013 REQ-FUNC-012 REQ-FUNC-039");
    if (TX_EN != 0 && RX_EN != 0 && MASTER_EN != 0 && LPBK_EN != 0)
      for (int cs = 0; cs < 5; cs++) for (int div = 1; div <= ((cs < 3) ? 8 : 2); div++) if ((cs != 2 && cs != 4) || FMT_EXT_EN != 0) begin
        for (int i = 1; i <= 6; i++) c[i] = 0;
        fmt = (cs == 2 || cs == 4) ? 5 : 1; sl = (cs == 2 || cs == 4) ? 4 : 2; dr = (cs == 3) ? 12 : 16;
        mt = (cs == 4) ? 32'hB : 32'hFFFFFFFF; mr = (cs == 4) ? 32'hE : 32'hFFFFFFFF; eq = (cs < 3);
        for (int lv = 0; lv < 4; lv++) begin
          feat_reset(0);
          dtx.master = 0; drx.master = 0; dtx.bclk_out = lv[1]; dtx.ws_out = lv[0]; drx.bclk_out = lv[1]; drx.ws_out = lv[0]; wait_m(10);
          cfg_unit(0, fmt, sl, 16, 16, 0, 0, mt, div, cs == 1, 1, 0, 1, 4);
          cfg_unit(1, fmt, sl, 16, dr, 0, 0, mr, div, cs == 1, 1, 0, 1, 4);
          wr32(R_GCTRL, 32'h100);
          ne = (cs == 4) ? 3 : sl; nw = (DEPTH / ne) * ne * LINES; if (nw > (16 / ne) * ne * LINES) nw = (16 / ne) * ne * LINES;
          txq.delete(); for (int i = 0; i < nw; i++) begin v = 1 + rnd32() % 65535; txq.push_back(v); wr32(U(0, R_DATA), v); end
          lpbk_predict(txq, exq, sl, 16, 16, dr, mt, mr, LINES); ne = exq.size();
          n0 = n_oe_pin; n1 = n_sd_oe;
          unit_en(1, 1 << C_SHR); wait_m(40); unit_en(0, 1 << C_ROLE);
          st = 0; se = 0; for (int t = 0; st[27:16] < ne && t < 4000; t++) begin rd32(R_IRAW, v); if (v[I_SYNC] && !v[I_TXUND]) se = 1; rd32(U(1, R_STS), st); end
          if (st[27:16] < ne) c[1]++;
          rd32(R_IRAW, v); if (se != 0 || (v[I_SYNC] && !v[I_TXUND])) c[4]++;
          bad = 0;
          for (int i = 0; i < ne; i++) begin
            rd32(U(1, R_DATA), v);
            if (v !== exq[i]) begin c[2]++; if (i < sl * LINES) bad++; end
            if (eq != 0 && v !== txq[i]) c[6]++;
          end
          if (bad != 0) c[5]++;
          if (n_oe_pin != n0 || n_sd_oe != n1) c[3]++;
        end
        check(c[1] == 0, $sformatf("L33-1 case %0d div %0d: words missing at %0d of 4 pin levels", cs, div, c[1]));
        check(c[2] == 0, $sformatf("L33-2 case %0d div %0d: %0d words differ from the predictor", cs, div, c[2]));
        check(c[3] == 0, $sformatf("L33-3 case %0d div %0d: a serial pin is driven at %0d of 4 pin levels", cs, div, c[3]));
        check(c[4] == 0, $sformatf("L33-4 case %0d div %0d: sync error at %0d of 4 pin levels", cs, div, c[4]));
        check(c[5] == 0, $sformatf("L33-5 case %0d div %0d: first frame wrong at %0d of 4 pin levels", cs, div, c[5]));
        if (eq != 0) check(c[6] == 0, $sformatf("L33-6 case %0d div %0d: %0d received words differ from the sent words", cs, div, c[6]));
      end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-034 group start (F-08)
task automatic t_group();
  int a, b, n0; logic [31:0] v;
  begin
    begin_test("TEST-034 group start", "F-08");
    if (TX_EN != 0 && RX_EN != 0 && MASTER_EN != 0) begin
      for (int o = 0; o < 2; o++) for (int d = 0; d < 6; d++) begin
        a = o; b = 1 - o;
        feat_reset(0); c_oe[0] = 0; c_oe[1] = 0;
        cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4); cfg_unit(1, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
        for (int i = 0; i < 4 * LINES; i++) wr32(U(0, R_DATA), i);
        n0 = n_oe_pin;
        unit_en(a, (1 << C_ROLE) | (1 << C_GRP) | (1 << C_AUTO));
        wait_m((d == 0) ? 0 : 60 + 37 * d);
        if (d > 2) begin
          rd32(U(a, R_STS), v); check(v[0] && n_oe_pin == n0, "the first unit waits, is busy and drives nothing");
        end
        if (d == 5) begin                                                // disabled while waiting, then a new start
          wr32(U(a, R_CTRL), 0); wait_m(200); rd32(U(a, R_STS), v);
          check(!v[0] && n_oe_pin == n0, "a waiting unit stops when it is disabled");
          unit_en(b, (1 << C_ROLE) | (1 << C_GRP) | (1 << C_AUTO)); wait_m(300);
          check(n_oe_pin == n0, "the other unit does not start with the dropped request");
          unit_en(a, (1 << C_ROLE) | (1 << C_GRP) | (1 << C_AUTO));
        end else unit_en(b, (1 << C_ROLE) | (1 << C_GRP) | (1 << C_AUTO));
        wait_m(500);
        check(c_oe[0] != 0 && c_oe[0] == c_oe[1], $sformatf("order %0d delay %0d: both units start in the same cycle (%0d, %0d)", o, d, c_oe[0], c_oe[1]));
        check(wst[0].size() > 1 && wst[1].size() > 1 && wst[0][0] == wst[1][0], "the first frame sync edges are in the same cycle");
      end
    end else if (MASTER_EN != 0) begin                                   // the other unit is not built: the bit is ignored
      a = (TX_EN != 0) ? 0 : 1; feat_reset(0); n0 = n_oe_pin;
      cfg_unit(a, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
      unit_en(a, (1 << C_ROLE) | (1 << C_GRP) | (1 << C_AUTO)); wait_m(400);
      check(n_oe_pin > n0, "a unit without partner starts alone");
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-035 interrupt outputs (F-09)
task automatic t_int();
  localparam logic [8:0] TXC = 9'h0E7, RXC = 9'h1F8;                     // section 8.1: shared causes 5 to 7 on both
  begin
    begin_test("TEST-035 interrupt outputs per unit", "F-09 REQ-IF-010");
    feat_reset(0);
    for (int i = 0; i < 9; i++) begin
      wr32(R_IEN, 0); wr32(R_IRAW, 32'h1FF); wait_apb(4);
      check(!irq && !irq_tx && !irq_rx, "no output without an enabled cause");
      wr32(R_IEN, 1 << i); wr32(R_IINJ, 1 << i); wait_apb(4);
      check(irq, $sformatf("cause %0d on the combined output", i));
      check(irq_tx == TXC[i] && irq_rx == RXC[i], $sformatf("cause %0d: tx %b rx %b", i, irq_tx, irq_rx));
      wr32(R_IEN, 0); wait_apb(3); check(!irq && !irq_tx && !irq_rx, "a masked cause leaves every output");
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- TEST-037 dead bit clock (BUG-007, passes on both versions)
task automatic t_dead();
  logic [31:0] v;
  begin
    begin_test("TEST-037 recovery from a dead bit clock", "BUG-007 REQ-FUNC-025 REQ-FUNC-026");
    for (int u = 0; u < 2; u++) if ((u == 0) ? (TX_EN != 0) : (RX_EN != 0)) begin
      feat_reset(0); dev_cfg(u, 1, 2, 16, 16, 0, 1, 0, 1, 32'h3);
      if (u == 0) begin dtx.master = 1; dtx.hp_ps = 8 * TM_PS; end else begin drx.master = 1; drx.src_en = 1; drx.hp_ps = 8 * TM_PS; end
      cfg_unit(u, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
      // enough words for every frame before the clock stops, so that no underrun hides the behavior
      if (u == 0) for (int i = 0; i < 12; i++) wr32(U(0, R_DATA), 32'h100 + i);
      unit_en(u, 1 << C_AUTO); wait_apb(20); if (u == 0) dtx.run = 1; else drx.run = 1;
      wait_m(512 * 2 + 200); dtx.clk_stop = 1; drx.clk_stop = 1; wait_m(100);
      wr32(U(u, R_CTRL), 0); wait_m(5000); rd32(U(u, R_STS), v); check(v[0], "busy stays set without a bit clock");
      wr32(U(u, R_CTRL), 32'h2); wait_m(200); rd32(U(u, R_STS), v); check(!v[0], "a soft reset ends busy");
      dtx.clk_stop = 0; drx.clk_stop = 0; dtx.run = 0; drx.run = 0;
    end
    end_test();
  end
endtask

// ---------------------------------------------------------------- options that are not built have no effect (REQ-PARAM-002)
task automatic t_absent();
  logic [31:0] v; int n0;
  begin
    begin_test("TEST-038 options that are not built", "REQ-PARAM-002");
    if (LINE_EN == 0 && TX_EN != 0) begin
      feat_reset(0); for (int i = 0; i < 3; i++) wr32(U(0, R_DATA), i); wr32(U(0, R_LINE), 0); wait_apb(40);
      rd32(U(0, R_STS), v); check(v[27:16] == 3, "line write has no effect");
    end
    if (AUD_EN == 0) begin
      if (TX_EN != 0) begin
        feat_reset(0); dev_cfg(0, 1, 2, 16, 16, 0, 1, 0, 1, 32'h3); dtx.cap_en = 1; dtx.master = 1; dtx.hp_ps = 8 * TM_PS;
        cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4);
        for (int i = 0; i < 4 * LINES; i++) wr32(U(0, R_DATA), tagv(i, 1));
        unit_en(0, (1 << C_MUTE) | (1 << C_MONO)); wait_apb(20); dtx.run = 1; wait_m(512 * 4);
        check(dtx.cap_val.size() >= 4 * LINES, "samples captured");
        for (int i = 0; i < 4 * LINES && i < dtx.cap_val.size(); i++) check(dtx.cap_val[i][15:0] == tagv(i, 1), "mute and mono have no effect");
        dtx.run = 0;
      end
      if (RX_EN != 0) begin
        feat_reset(0); dev_cfg(1, 1, 2, 16, 8, 0, 1, 0, 1, 32'h3); drx.src_en = 1; drx.master = 1; drx.hp_ps = 8 * TM_PS;
        cfg_unit(1, 1, 2, 16, 8, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4); wr32(U(1, R_SIL), 1);
        for (int i = 0; i < 4 * LINES; i++) drx.src_q.push_back(32'h80 + i);
        unit_en(1, (1 << C_SEXT) | (1 << C_MONO) | (1 << C_AUTO)); wait_apb(20); drx.run = 1; wait_m(512 * 5);
        for (int i = 0; i < 4 * LINES; i++) begin rd32(U(1, R_DATA), v); check(v == 32'h80 + i, "sign extension and mono have no effect"); end
        rd32(R_IRAW, v); check(!v[I_SIL], "no silence cause"); drx.run = 0;
      end
    end
    if (LPBK_EN == 0 && TX_EN != 0 && MASTER_EN != 0) begin
      feat_reset(0); wr32(R_GCTRL, 32'h100); cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'h3, 2, 0, 1, 0, 1, 4); n0 = n_oe_pin;
      unit_en(0, (1 << C_ROLE) | (1 << C_AUTO)); wait_m(300); check(n_oe_pin > n0, "loopback has no effect: the pins are driven");
    end
    end_test();
  end
endtask
