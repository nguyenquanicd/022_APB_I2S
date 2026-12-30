// =====================================================================================
// Group Q: random combined traffic for the independent models MDL-07 (DMA handshake) and MDL-08 (registers, interrupts,
// level), plan 9. The models judge every cycle; the checks below are a second, separate opinion made from word numbers and
// from the writes of the test. No signal inside the design is read.
// =====================================================================================
function automatic logic [31:0] q_word(input int i);     // numbered word, never 0
  return 32'hA500_0001 + 32'(i);
endfunction
// starts a serial stream of 2 slots of 32 bits: u = 0 transmit, 1 receive with n numbered words; the IP is master if built
task automatic q_stream(input int u, input int dv, input int n, input int wm, input int bits);
  bit ipm;
  begin
    ipm = (MASTER_EN != 0) && (dv[0] == 0);
    dev_cfg(u, 1, 2, 32, 32, 0, 1, 0, 1, 32'hFFFFFFFF);
    cfg_unit(u, 1, 2, 32, 32, 0, 0, 32'hFFFFFFFF, dv, 0, 1, 0, 1, wm);
    if (u == 0) begin dtx.cap_en = 1; dtx.master = !ipm; dtx.div = dv; dtx.hp_ps = dv * TM_PS; end
    else begin
      drx.src_en = 1; drx.master = !ipm; drx.div = dv; drx.hp_ps = dv * TM_PS;
      for (int i = 0; i < n; i++) drx.src_q.push_back(q_word(i));
    end
    wr32(U(u, R_CTRL), bits | (ipm ? (1 << C_ROLE) : 0));
    if (ipm) begin if (u == 0) dtx.run = 1; else drx.run = 1; end
    unit_en(u, bits | (ipm ? (1 << C_ROLE) : 0));
    if (!ipm) begin wait_apb(20); wait_m(8); if (u == 0) dtx.run = 1; else drx.run = 1; end
  end
endtask
// captured words of the transmit device in order; zeros are frames without data (automatic restart)
function automatic int q_tx_order(input int n);
  int k;
  begin
    k = 0;
    for (int i = 0; i < dtx.cap_val.size(); i++)
      if (dtx.cap_val[i] !== 32'h0) begin if (dtx.cap_val[i] !== q_word(k)) return -1 - i; k++; end
    return (k > n) ? -1000000 - k : k;
  end
endfunction

/* ---------------------------------------------------------------------------------------
TEST-060  DMA in both directions at the same time
Priority            : 1 (lost or doubled words)
Purpose             : request, single and acknowledge of both directions stay right while bursts, single transfers and serial
                      words mix, for APB clocks from about 1.4 times faster to 4 times slower than the master clock
Requirements        : REQ-FUNC-016, REQ-FUNC-028, REQ-FUNC-029, REQ-FUNC-030, REQ-IF-012, INV-006, OP-012, OP-013
Configuration       : builds with PARA_I2S_DMA_EN = 1; 2 slots of 32 bits; watermark, burst, acknowledge length random
Software flow       : 1 reset; 2 configure; 3 DMA enable on and off with the unit stopped; 4 enable both units; 5 serve requests
                      and singles; 6 stop; 7 read the causes
Checks (P60-1 to P60-7 for each of 3 APB periods and 2 rounds)
  P60-1 stopped transmitter, level 0: the request rises, and falls when the DMA enable bit is cleared   (REQ-FUNC-028)
  P60-2 all words leave the transmitter once and in order                                               (REQ-FUNC-030)
  P60-3 all received words are read once and in order; no read finds an empty FIFO                      (REQ-FUNC-029)
  P60-4 no transmit overrun: a request or a single is never raised without a free word                  (REQ-FUNC-029)
  P60-5 at least 3 bursts for each direction happened
  P60-6 at least 3 single transfers for each direction happened
  P60-7 stopped units with the DMA enable bits cleared: no request
Oracle              : MDL-07 and MDL-08 in every cycle; word numbers
Defect targeted     : M08 to M10, M57, M58, M63 to M66
Replay              : verificationbuild.sh q --group=Q ; Vtb_i2s +TEST=T060 +SEED=1.  Waveform: +SHORT +VCD=<file>
--------------------------------------------------------------------------------------- */
int q_ack_len [0:1];
bit q_ack_go [0:1];
always begin @(posedge clk_apb); if (q_ack_go[0]) begin #1 dma_tx_ack = 1; repeat (1 + q_ack_len[0]) @(posedge clk_apb); #1 dma_tx_ack = 0; q_ack_go[0] = 0; end end
always begin @(posedge clk_apb); if (q_ack_go[1]) begin #1 dma_rx_ack = 1; repeat (1 + q_ack_len[1]) @(posedge clk_apb); #1 dma_rx_ack = 0; q_ack_go[1] = 0; end end
task automatic q_ack(input int u);
  begin q_ack_len[u] = (rnd(3) == 0) ? rnd(21) : rnd(4); q_ack_go[u] = 1; end
endtask
task automatic t_dma_both();
  localparam int APS [0:2] = '{7300, 13000, 40000};
  int aps0, cap, n, wmt, wmr, k, got, nb [0:1], ns [0:1], bad, empt, t, len, dv;
  logic [31:0] v; bit sh, hi, tq, ts, rq, rs, ft, fr, sg; bit md [0:1];     // md: 0 bursts, 1 single transfers
  begin
    begin_test("TEST-060 DMA in both directions at the same time", "REQ-FUNC-016 REQ-FUNC-028..030 REQ-IF-012 INV-006");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); aps0 = apb_ps; cap = DEPTH * LINES;
    if (DMA_EN != 0) for (int a = 0; a < 3; a++) for (int r = 0; r < 2; r++) if (!sh || (a == 1 && r == 0)) begin
      apb_ps = APS[a]; feat_reset(0); q_ack_go = '{0, 0};
      dv = (a == 2) ? (20 + r) : (8 + r); n = sh ? cap : 6 * cap; if (n > 128) n = (cap > 64) ? 2 * cap : 128; n = (n / (2 * LINES)) * 2 * LINES;
      wmt = 2 * LINES - 1 + rnd(cap - 2 * LINES + 1); wmr = 1 + rnd((cap + 1) / 4 + 1);
      // a watermark below one frame - 1 could leave a part of a frame that is neither sent nor requested (REQ-FUNC-032)
      k = 0; got = 0; bad = 0; empt = 0; nb = '{0, 0}; ns = '{0, 0}; md = '{0, 0};
      if (TX_EN != 0) begin
        wr32(U(0, R_FIFO), wmt); wr32(U(0, R_CTRL), 1 << C_DMA); dma_en_tx = 1; wait_apb(6); hi = dma_tx_req;
        wr32(U(0, R_CTRL), 0); dma_en_tx = 0; wait_apb(6);
        check(hi && !dma_tx_req, "P60-1 request with the DMA enable bit, none without it");
        dma_en_tx = 1; q_stream(0, dv, 0, wmt, (1 << C_AUTO) | (1 << C_DMA));
      end
      if (RX_EN != 0) begin dma_en_rx = 1; q_stream(1, dv, n, wmr, (1 << C_AUTO) | (1 << C_DMA)); end
      t = 0;
      while (((TX_EN != 0 && k < n) || (RX_EN != 0 && got < n)) && t < 200000) begin
        @(posedge clk_apb); t++;
        tq = dma_tx_req; ts = dma_tx_single; rq = dma_rx_req; rs = dma_rx_single;
        ft = !dma_tx_ack && !q_ack_go[0]; fr = !dma_rx_ack && !q_ack_go[1];    // the handshake is free, sampled together with the request
        if (TX_EN != 0 && k < n && ft && ((md[0] || n - k < 8) ? ts : tq)) begin      // the last 7 words are always single transfers
          sg = md[0] || (n - k < 8); len = sg ? 1 : 1 + rnd((cap - wmt < n / 10) ? cap - wmt : n / 10); if (!sg && len > n - k - 7) len = n - k - 7;
          for (int i = 0; i < len; i++) begin wr32(U(0, R_DATA), q_word(k)); k++; end
          if (sg) ns[0]++; else nb[0]++;
          if (rnd(4) == 0) md[0] = !md[0];
          q_ack(0);
        end
        if (RX_EN != 0 && got < n && fr && ((md[1] || n - got < wmr + 7) ? rs : rq)) begin
          sg = md[1] || (n - got < wmr + 7); len = sg ? 1 : 1 + rnd((wmr < n / 10) ? wmr : n / 10);
          for (int i = 0; i < len; i++) begin
            rd32(U(1, R_DATA), v); if (v === 32'h0) begin empt++; end else begin if (v !== q_word(got)) bad++; got++; end
          end
          if (sg) ns[1]++; else nb[1]++;
          if (rnd(4) == 0) md[1] = !md[1];
          q_ack(1);
        end
      end
      while (q_ack_go[0] || q_ack_go[1]) wait_apb(1);
      wait_m(2 * 64 * 2 * dv * (2 + cap / (2 * LINES)));
      if (TX_EN != 0) begin
        check(q_tx_order(n) == n, $sformatf("P60-2 words sent %0d of %0d (negative: place of the first wrong one)", q_tx_order(n), n));
        rd32(R_IRAW, v); check(!v[I_TXOVR], "P60-4 no transmit overrun");
        check(nb[0] >= 3 && ns[0] >= 3 || sh, $sformatf("P60-5, P60-6 transmit: %0d bursts, %0d singles", nb[0], ns[0]));
        dma_en_tx = 0; unit_dis(0); dtx.run = 0;
      end
      if (RX_EN != 0) begin
        check(got == n && bad == 0 && empt == 0, $sformatf("P60-3 words read %0d of %0d, wrong %0d, empty reads %0d", got, n, bad, empt));
        check(nb[1] >= 3 && ns[1] >= 3 || sh, $sformatf("P60-5, P60-6 receive: %0d bursts, %0d singles", nb[1], ns[1]));
        dma_en_rx = 0; unit_dis(1); drx.run = 0;
      end
      wait_apb(6); check(!dma_tx_req && !dma_rx_req, "P60-7 no request with the DMA enable bits cleared");
    end
    apb_ps = aps0; if (sh) wf_end(); hw_reset();
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-061  Random register and interrupt traffic
Priority            : 1 (lost interrupt, wrong register value)
Purpose             : every register keeps its own value under random accesses with byte lanes and errors, and no cause is lost
                      when software clears it in the cycle in which it is set
Requirements        : REQ-IF-003 to REQ-IF-006, REQ-IF-009, REQ-IF-010, REQ-IF-013, REQ-FUNC-024, REQ-REG-005 to REQ-REG-008
Configuration       : every build; i_slverr_en 0 and 1; APB period 7.3, 13 and 40 ns
Software flow       : 1 reset; 2 random writes and reads of all addresses with both units stopped; 3 start both units;
                      4 random enable, injection, clear and status reads; 5 clear the frame-done cause without a pause
Checks (for each build; P61-1 to P61-3 for both values of i_slverr_en)
  P61-1 a register without side effect reads back the bytes that were written                           (REQ-IF-003, 11.4)
  P61-2 with i_slverr_en = 1 a partial or misaligned access gives an error, with 0 it gives none        (REQ-IF-003)
  P61-3 an address that is not a register reads 0 without an error                                      (REQ-IF-004)
  P61-4 units running: the three pins equal the OR of their masked causes, when nothing changes         (REQ-IF-013)
  P61-5 an injected bit that was cleared before is set, and stays cleared until the next rising edge    (REQ-IF-010)
  P61-6 frame-done cleared again and again: one interrupt for each frame, none lost                     (REQ-IF-010, 11.4)
  P61-7 the same with the frames of the other unit selected                                             (REQ-FUNC-024)
Oracle              : MDL-08 in every cycle; shadow array and frame count of the test
Defect targeted     : M03, M16, M36, M67 to M72
Replay              : verificationbuild.sh q --group=Q ; Vtb_i2s +TEST=T061 +SEED=1
--------------------------------------------------------------------------------------- */
int q_int_rise = 0; bit q_int_en = 0; logic q_int_d = 0;
always @(posedge clk_apb) begin if (q_int_en && irq && !q_int_d) q_int_rise++; q_int_d = irq; end
task automatic t_reg_random();
  localparam int APS [0:2] = '{7300, 13000, 40000};
  localparam int NA = 14;
  logic [15:0] ad [0:NA-1]; logic [31:0] shd [0:NA-1]; logic [31:0] msk [0:NA-1];
  int aps0, i, b1, b2, b3, nerr, f0, f1, nf; logic [31:0] v, d, lane; logic [3:0] st; bit e, sh; logic se0;
  begin
    begin_test("TEST-061 random register and interrupt traffic", "REQ-IF-003..006 REQ-IF-009 REQ-IF-010 REQ-IF-013 REQ-FUNC-024");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); aps0 = apb_ps; se0 = slverr_en;
    ad[0] = R_IEN; ad[1] = R_IINJ;
    for (int u = 0; u < 2; u++) begin
      ad[2 + 6 * u] = U(u, R_FRAME); ad[3 + 6 * u] = U(u, R_SYNC); ad[4 + 6 * u] = U(u, R_CLK);
      ad[5 + 6 * u] = U(u, R_MASK);  ad[6 + 6 * u] = U(u, R_FIFO); ad[7 + 6 * u] = U(u, R_TMO);
    end
    for (int a = 0; a < 3; a++) for (int s = 0; s < 2; s++) if (!sh || (a == 1 && s == 1)) begin
      apb_ps = APS[a]; slverr_en = s[0]; feat_reset(0); b1 = 0; b2 = 0; b3 = 0; nerr = 0;
      // the bits that a build has: write ones, read back; MDL-08 judges which bits must be there
      for (int k = 0; k < NA; k++) begin wr32(ad[k], 32'hFFFFFFFF); rd32(ad[k], msk[k]); shd[k] = msk[k]; end
      for (int k = 0; k < (sh ? 20 : 200); k++) begin
        i = rnd(NA); st = (rnd(2) == 0) ? 4'hF : 4'(rnd(16)); d = rnd32(); e = 0;
        lane = {{8{st[3]}}, {8{st[2]}}, {8{st[1]}}, {8{st[0]}}};
        case ((sh && k == 3) ? 1 : rnd(8))   // the short run always has an error response
          0: begin apb_xfer(0, 16'h0300 + 16'(4 * rnd(64)), 0, 0, 0, v, e); if (v !== 0 || e) b3++; end
          1: begin apb_xfer(1, ad[i] + 16'(1 + rnd(3)), d, 4'hF, 0, v, e); if (e !== slverr_en) b2++; nerr++; end
          2: begin apb_xfer(0, 16'(4 * rnd(9)), 0, 0, 0, v, e); if (e) b2++; end   // global block, judged by MDL-08
          default: begin
            apb_xfer(1, ad[i], d, st, 0, v, e);
            if (e !== (slverr_en && st != 4'hF)) b2++;
            if (!e) shd[i] = ((shd[i] & ~lane) | (d & lane)) & msk[i];
            if (rnd(2) == 0) i = rnd(NA);
            rd32(ad[i], v); if (v !== shd[i]) b1++;
          end
        endcase
      end
      check(b1 == 0, $sformatf("P61-1 registers read back what was written (%0d wrong)", b1));
      check(b2 == 0 && nerr > 0, $sformatf("P61-2 error responses (%0d wrong)", b2));
      check(b3 == 0, $sformatf("P61-3 reserved addresses (%0d wrong)", b3));
    end
    slverr_en = se0;
    // ---- causes with both units running
    for (int a = 0; a < 3; a++) if (!sh || a == 1) begin
      apb_ps = APS[a]; feat_reset(0); b1 = 0; b2 = 0;
      if (TX_EN != 0) q_stream(0, 4, 0, 0, 1 << C_AUTO);
      if (RX_EN != 0) q_stream(1, 5, 400, 1, 1 << C_AUTO);
      for (int k = 0; k < (sh ? 10 : 60); k++) begin
        logic [31:0] en, st1, st2; bit p, pt, pr;
        en = rnd32() & 32'h1FF; wr32(R_IEN, en); wr32(R_IINJ, 0); d = 32'h1 << rnd(9);
        wr32(R_IRAW, d); wr32(R_IINJ, d); wait_apb(3);
        rd32(R_IRAW, v); if ((v & d) == 0) b2++;
        wr32(R_IRAW, rnd32() & 32'h1FF);
        rd32(R_ISTS, st1); wait_apb(2); p = irq; pt = irq_tx; pr = irq_rx; rd32(R_ISTS, st2);
        if (st1 === st2 && (p !== |(st1 & 32'h1FF) || pt !== |(st1 & 32'h0E7) || pr !== |(st1 & 32'h1F8))) b1++;
      end
      check(b1 == 0, $sformatf("P61-4 interrupt pins (%0d wrong)", b1));
      check(b2 == 0, $sformatf("P61-5 injected causes (%0d missing)", b2));
      for (int u = 0; u < 2; u++) if ((u == 0) ? (TX_EN != 0) : (RX_EN != 0)) begin
        // the frames are counted on the pins: 2 slots of 32 bits, 64 bit clocks
        wr32(R_GCTRL, u << 4); wr32(R_IINJ, 0); wr32(R_IEN, 1 << I_FRM); wr32(R_IRAW, 1 << I_FRM); wait_apb(12);
        nf = 0; f0 = 0; f1 = 0; q_int_rise = 0; q_int_en = 1;
        fork
          begin : count_frames
            logic wd; wd = (u == 0) ? dut_ws(0) : dut_ws(1);
            forever begin @(posedge clk_mclk); if (wd && !dut_ws(u)) f0++; wd = dut_ws(u); end
          end
          begin while (f0 < (sh ? 4 : 40)) wr32(R_IRAW, 1 << I_FRM); end
        join_any
        disable count_frames;
        wait_apb(2); q_int_en = 0; wr32(R_IEN, 0);
        check(q_int_rise >= f0 - 1 && q_int_rise <= f0 + 1,
              $sformatf("P61-%0d frame-done of unit %0d: %0d interrupts for %0d frames", 6 + u, u, q_int_rise, f0));
      end
      if (TX_EN != 0) begin unit_dis(0); dtx.run = 0; end
      if (RX_EN != 0) begin unit_dis(1); drx.run = 0; end
    end
    apb_ps = aps0; if (sh) wf_end(); hw_reset();
    end_test();
  end
endtask
// frame sync pin of a unit, driven by the IP or by the device
function automatic logic dut_ws(input int u);
  return (u == 0) ? (ws_tx_oe ? ws_tx : dev_tx_ws) : (ws_rx_oe ? ws_rx : dev_rx_ws);
endfunction

/* ---------------------------------------------------------------------------------------
TEST-062  Errors, silence, flush, soft reset and line change in random order
Priority            : 1 (recovery)
Purpose             : after any order of errors and recoveries the causes, the levels and the word order are right again
Requirements        : REQ-FUNC-013 to REQ-FUNC-015, REQ-FUNC-022, REQ-FUNC-023, REQ-FUNC-025, REQ-FUNC-032, REQ-FUNC-037,
                      REQ-FUNC-038, REQ-REG-006, ERR-001 to ERR-005
Configuration       : every build; both units slaves; APB period 7.3, 13 and 40 ns
Software flow       : 1 reset; 2 start the receiver; 3 one of six random actions; 4 read cause and level; 5 clear; 6 repeat;
                      7 stop, flush, start again and move numbered words
Checks (one for each action; P62-7 at the end of each round)
  P62-1 false frame sync: sync cause and unit flag, no flag in the other unit                           (REQ-FUNC-022)
  P62-2 stopped bit clock: hung cause and unit flag, no flag in the other unit                          (REQ-FUNC-023)
  P62-3 FIFO not read: overrun cause, level not above the capacity                                      (REQ-FUNC-015)
  P62-4 flush, soft reset or line write: level 0 as soon as busy shows the end, reads give 0            (REQ-FUNC-025, 038)
  P62-5 write to a full transmit FIFO: overrun cause, level equals the capacity                         (REQ-FUNC-030)
  P62-6 zeros for the programmed number of frames: silence cause                                        (REQ-FUNC-037)
  P62-7 after the round: stop, flush, start: all numbered words arrive in order                         (REQ-FUNC-012)
  P62-8 false frame sync at a slave transmitter: cause and flag of the transmitter only                 (REQ-FUNC-022)
  P62-9 stopped bit clock at a slave transmitter: cause and flag of the transmitter only                (REQ-FUNC-023)
Oracle              : MDL-08 in every cycle; capacity and word numbers
Defect targeted     : M04, M13, M14, M30, M37, M73, M74
Replay              : verificationbuild.sh q --group=Q ; Vtb_i2s +TEST=T062 +SEED=1
--------------------------------------------------------------------------------------- */
// empties the receive FIFO by its level: a word can have the value 0
task automatic q_drain();
  logic [31:0] v, w;
  begin do begin rd32(U(1, R_STS), v); if (v[27:16] != 0) rd32(U(1, R_DATA), w); end while (v[27:16] != 0); end
endtask
task automatic t_err_random();
  localparam int APS [0:2] = '{7300, 13000, 40000};
  int aps0, cap, t, act, last, bad, k, nk [0:1]; logic [31:0] v, w; bit sh;
  begin
    begin_test("TEST-062 errors and recoveries in random order", "REQ-FUNC-013..015 REQ-FUNC-022 REQ-FUNC-023 REQ-FUNC-025 REQ-FUNC-032 REQ-FUNC-037 REQ-FUNC-038");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); aps0 = apb_ps; cap = DEPTH * LINES;
    for (int a = 0; a < 3; a++) if (!sh || a == 1) begin
      apb_ps = APS[a]; feat_reset(0); last = -1; nk = '{rnd(3), rnd(3)};
      if (RX_EN != 0) begin
        dev_cfg(1, 1, 2, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); drx.src_en = 1; drx.master = 1; drx.hp_ps = 5 * TM_PS;
        cfg_unit(1, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, 2, 0, 1, 0, 1, cap);
        if (HUNG_EN != 0) wr32(U(1, R_TMO), 2);
        if (AUD_EN != 0) wr32(U(1, R_SIL), 3);
        for (int i = 0; i < 200; i++) drx.src_q.push_back(32'h1000 + i);
        unit_en(1, 1 << C_AUTO); wait_apb(20); wait_m(8); drx.run = 1;
      end
      for (int n = 0; n < (sh ? 6 : 14); n++) begin
        do act = sh ? n : rnd(6); while (act == last);
        last = act;
        if (RX_EN != 0) while (drx.src_q.size() < (DEPTH + 60) * LINES) drx.src_q.push_back(32'h2000 + rnd(256));   // never runs dry
        case (act)
          0: if (RX_EN != 0) begin
            wr32(R_IRAW, 32'h1FF); wr32(U(1, R_STS), 32'h30); drx.glitch_t = 20; wait_m(32 * 10 * 2); drx.glitch_t = -1;
            wait_m(40); wait_apb(12); rd32(R_IRAW, v); rd32(U(1, R_STS), w);
            check(v[I_SYNC] && w[4], "P62-1 false frame sync: cause and flag"); rd32(U(0, R_STS), w); check(!w[4], "P62-1 no flag in the other unit");
          end
          1: if (RX_EN != 0 && HUNG_EN != 0) begin
            wr32(R_IRAW, 32'h1FF); wr32(U(1, R_STS), 32'h30); drx.clk_stop = 1; wait_m(3 * 256 + 60); wait_apb(12);
            rd32(R_IRAW, v); rd32(U(1, R_STS), w); check(v[I_HUNG] && w[5], "P62-2 stopped bit clock: cause and flag");
            rd32(U(0, R_STS), w); check(!w[5], "P62-2 no flag in the other unit"); drx.clk_stop = 0; wait_m(700);
          end
          2: if (RX_EN != 0) begin
            // with automatic restart the cause is set once for each overrun (REQ-FUNC-032): empty the FIFO first
            q_drain(); wait_m(640); q_drain();
            wr32(R_IRAW, 32'h1FF); wait_m((DEPTH / 2 + 3) * 320); wait_apb(12); rd32(R_IRAW, v); rd32(U(1, R_STS), w);
            check(v[I_RXOVR] && w[27:16] <= cap, $sformatf("P62-3 overrun cause %b, level %0d", v[I_RXOVR], w[27:16]));
          end
          3: for (int u = 0; u < 2; u++) if ((u == 0) ? (TX_EN != 0) : (RX_EN != 0)) begin
            // the three actions take turns, and each of them finds words in the FIFO
            t = 0; rd32(U(u, R_STS), v);
            if (u == 0 && v[27:16] == 0) for (int i = 0; i < 2 * LINES; i++) wr32(U(0, R_DATA), q_word(i));
            while (u == 1 && v[27:16] == 0 && t < 400) begin wait_m(20); rd32(U(1, R_STS), v); t++; end
            if (u == 1) begin unit_dis(1); end
            rd32(U(u, R_STS), v); check(v[27:16] != 0, $sformatf("P62-4 unit %0d: words in the FIFO before the action", u));
            k = nk[u]; nk[u] = (nk[u] + 1) % 3;
            if (k == 2 && LINE_EN != 0) wr32(U(u, R_LINE), 32'hF);
            else wr32(U(u, R_CTRL), (k == 0) ? (1 << C_FLUSH) : (1 << C_SRST));
            t = 0; do begin rd32(U(u, R_STS), v); t++; end while (v[0] && t < 400);
            bad = (v[27:16] != 0 || !v[1]) ? 1 : 0;
            if (u == 1) begin rd32(U(1, R_DATA), w); if (w !== 0) bad++; end
            check(bad == 0 && t < 400, $sformatf("P62-4 unit %0d action %0d: level %0d after busy", u, k, v[27:16]));
            if (u == 1) unit_en(1, 1 << C_AUTO);
          end
          4: if (TX_EN != 0) begin
            wr32(R_IRAW, 32'h1FF); rd32(U(0, R_STS), v); k = cap - v[27:16];
            for (int i = 0; i <= k; i++) wr32(U(0, R_DATA), rnd32());
            wait_apb(3); rd32(R_IRAW, v); rd32(U(0, R_STS), w);
            check(v[I_TXOVR] && w[27:16] == cap && w[2], $sformatf("P62-5 full transmit FIFO: cause %b level %0d", v[I_TXOVR], w[27:16]));
          end
          5: if (RX_EN != 0 && AUD_EN != 0) begin
            // four frames with sound first: the cause comes again only after a nonzero sample
            drx.src_q.delete(); for (int i = 0; i < 8 * LINES; i++) drx.src_q.push_back(32'h2000 + i);
            for (int i = 0; i < 14 * LINES; i++) drx.src_q.push_back(0);
            wait_m(5 * 320); wr32(R_IRAW, 32'h1FF); wait_m(5 * 320); wait_apb(12); rd32(R_IRAW, v);
            wait_m(1 * 320); for (int i = 0; i < 200; i++) drx.src_q.push_back(32'h3000 + i);
            check(v[I_SIL], "P62-6 silence cause after three frames of zeros");
          end
          default: ;
        endcase
      end
      if (RX_EN != 0) begin
        drx.run = 0; wait_m(30); drx.clk_stop = 0;
        wr32(U(1, R_CTRL), 0); wr32(U(1, R_CTRL), 1 << C_SRST); t = 0; do begin rd32(U(1, R_STS), v); t++; end while (v[0] && t < 400);
        wr32(U(1, R_SIL), 0); wr32(U(1, R_TMO), 0); drx.reset_tracker(); drx.clear_results(); drx.src_q.delete();
        q_stream(1, 5, cap, 1, 0); t = 0; do begin wait_m(100); rd32(U(1, R_STS), v); t++; end while (v[27:16] < cap - 2 * LINES && t < 4000);
        bad = 0; for (int i = 0; i < cap - 2 * LINES; i++) begin rd32(U(1, R_DATA), v); if (v !== q_word(i)) bad++; end
        check(bad == 0 && t < 4000, $sformatf("P62-7 words after the recovery (%0d wrong)", bad));
        unit_dis(1); drx.run = 0;
      end
      // the same two serial errors at the transmitter as a slave; the receiver is stopped
      if (TX_EN != 0) begin
        wr32(U(0, R_CTRL), 1 << C_SRST); t = 0; do begin rd32(U(0, R_STS), v); t++; end while (v[0] && t < 400);
        dtx.reset_tracker(); dtx.clear_results();
        dev_cfg(0, 1, 2, 16, 16, 0, 1, 0, 1, 32'hFFFFFFFF); dtx.cap_en = 1; dtx.master = 1; dtx.hp_ps = 5 * TM_PS;
        cfg_unit(0, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, 2, 0, 1, 0, 1, 1);
        if (HUNG_EN != 0) wr32(U(0, R_TMO), 2);
        for (int i = 0; i < cap; i++) wr32(U(0, R_DATA), q_word(i));
        wr32(R_IRAW, 32'h1FF); wr32(U(0, R_STS), 32'h30);     // causes of the receiver from the actions above
        unit_en(0, 1 << C_AUTO); wait_apb(20); wait_m(8); dtx.run = 1; wait_m(2 * 320);
        rd32(R_IRAW, v); rd32(U(0, R_STS), w); check(!v[I_SYNC] && !w[4], "P62-8 transmitter: no sync error in a clean stream");
        dtx.glitch_t = 20; wait_m(2 * 320); dtx.glitch_t = -1; wait_m(40); wait_apb(12);
        rd32(R_IRAW, v); rd32(U(0, R_STS), w); check(v[I_SYNC] && w[4], "P62-8 transmitter, false frame sync: cause and flag");
        if (RX_EN != 0) begin rd32(U(1, R_STS), w); check(!w[4], "P62-8 no flag in the receiver"); end
        if (HUNG_EN != 0) begin
          wr32(R_IRAW, 32'h1FF); wr32(U(0, R_STS), 32'h30); dtx.clk_stop = 1; wait_m(3 * 256 + 60); wait_apb(12);
          rd32(R_IRAW, v); rd32(U(0, R_STS), w); check(v[I_HUNG] && w[5], "P62-9 transmitter, stopped bit clock: cause and flag");
          if (RX_EN != 0) begin rd32(U(1, R_STS), w); check(!w[5], "P62-9 no flag in the receiver"); end
          dtx.clk_stop = 0; wait_m(700); wr32(U(0, R_TMO), 0);
        end
        unit_dis(0); dtx.run = 0;
      end
    end
    apb_ps = aps0; if (sh) wf_end(); hw_reset();
    end_test();
  end
endtask
