// =====================================================================================
// Group O: FIFO accesses at the smallest APB distance (plan 6, DEC-035). The expected words and levels come from a
// count model in this file and from the word numbers that the serial model i2s_dev sends or captures. No signal inside
// the design is read.
// =====================================================================================
// Next word number: 1 to 255, never 0, so that a read of an empty FIFO (0) is told from a word
function automatic logic [31:0] seqno(input int i);
  return 32'((i % 255) + 1);
endfunction
// The model sends words numbered from 0 on; the receive unit is a slave with 2 slots of 8 bits
task automatic rx_source(input int hp, input int n, input int wm);
  begin
    dev_cfg(1, 1, 2, 8, 8, 0, 1, 0, 1, 32'hFFFFFFFF); drx.src_en = 1; drx.hp_ps = hp * TM_PS;
    for (int i = 0; i < n; i++) drx.src_q.push_back(seqno(i));
    cfg_unit(1, 1, 2, 8, 8, 0, 0, 32'hFFFFFFFF, 2, 0, 1, 0, 1, wm);
  end
endtask
// Fill the receive FIFO with at least nset words of each line, stop the unit and return the level
task automatic rx_fill(input int nset, output int level);
  logic [31:0] v; int n;
  begin
    drx.run = 0; drx.master = 0; wait_m(40); drx.reset_tracker(); drx.clear_results();
    rx_source(4, 2 * DEPTH * LINES, 1); unit_en(1, 0); wait_apb(20); drx.master = 1; drx.run = 1;
    n = 0; v = 0;
    while (v[27:16] < nset * LINES && n < 4000) begin wait_m(20); rd32(U(1, R_STS), v); n++; end
    unit_dis(1); drx.run = 0; wait_apb(20); rd32(U(1, R_STS), v); level = v[27:16];
  end
endtask

// Pins only: the DMA request rises in the cycle directly after a transfer has ended
bit o_arm = 0, o_rise = 0, o_xf = 0; logic o_rq = 0;
always @(posedge clk_apb) begin
  if (o_arm && o_xf && dma_rx_req && !o_rq) o_rise = 1;
  o_rq = dma_rx_req; o_xf = psel && penable && pready;
end
/* ---------------------------------------------------------------------------------------
TEST-052  FIFO accesses at the smallest APB distance
Priority            : 1 (data loss: a word that arrives next to a read of an empty FIFO)
Purpose             : every word that enters the receive FIFO is read once and in order, and the level, the flags and the
                      DMA outputs count each access at once, also when transfers follow each other without an idle cycle
Requirements        : REQ-FUNC-012, REQ-FUNC-013, REQ-FUNC-016, REQ-FUNC-028 to REQ-FUNC-030, REQ-FUNC-025, REQ-FUNC-038,
                      INV-001, INV-006, DEC-033, DEC-035
Configuration       : every build; 2 slots of 8 bits; APB period 7.3, 13 and 21 ns; bit clock = master clock / 8, 10, 14
Software flow       : 1 reset; 2 write frame, sync, clock, mask, FIFO registers; 3 enable; 4 read the data register without
                      a look at the flags, or after the DMA request; 5 disable, poll busy; 6 read data and status in turn;
                      7 flush, soft reset or line register write directly after a data read
Stimulus            : numbered words from the model as master; transfers back to back, with one idle cycle, or with random gaps
Checks (deadline of a stream: its length on the wire plus 20 word times)
  O52-1 blind reads: every word is read once, in order                         (REQ-FUNC-012, INV-001)
  O52-2 blind reads: the FIFO was empty for at least 50 of the reads, so the case was reached
  O52-3 receive level and empty flag right after each read equal the count model (REQ-FUNC-016, DEC-033)
  O52-4 receive words of a full FIFO in order over all lines; an empty FIFO reads 0 (REQ-FUNC-030)
  O52-5 transmit level, empty and full flag right after each write equal the count model (REQ-FUNC-016)
  O52-6 transmit words written back to back leave in order on all lines       (REQ-FUNC-012)
  O52-7 flush, soft reset, line write 0 to 3 cycles behind a read: level 0, a read gives 0 (REQ-FUNC-025, REQ-FUNC-038)
  O52-8 the words that follow come in order from line 0 on
  O52-9 DMA: request and single never lead to a read of an empty FIFO; no word lost (REQ-FUNC-028, REQ-FUNC-029)
  O52-10 a word arrives next to a processor read: a new request comes only with a watermark of words (REQ-FUNC-028)
Expected end state  : all words read, level 0
Defect targeted     : loss of a word by a late pop (trial versions of plan 6); injected bugs M55 to M60
Oracle              : word numbers and count model of this file; i2s_dev is qualified by tb_i2s_dev_qual.sv
Replay              : verificationbuild.sh o --group=O ; Vtb_i2s +TEST=T052 +SEED=1
Waveform            : +TEST=T052 +SHORT +VCD=<file> runs one blind-read stream
--------------------------------------------------------------------------------------- */
task automatic t_fifo_distance();
  localparam int APS [0:2] = '{7300, 13000, 21000};
  localparam int HPS [0:2] = '{4, 5, 7};
  int aps0, n, got, zeros, bad, lost, lvl, exp_n, bflag, nrd, tot; logic [31:0] v; bit sh, single_hit; time t_end;
  begin
    begin_test("TEST-052 FIFO accesses at the smallest APB distance", "REQ-FUNC-012 REQ-FUNC-016 REQ-FUNC-028..030 DEC-035");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); aps0 = apb_ps; tot = DEPTH * LINES;
    if (RX_EN != 0) begin
      // ---- blind reads of an almost empty FIFO
      for (int a = 0; a < 3; a++) for (int h = 0; h < 3; h++) for (int g = 0; g < 3; g++) if (!sh || (a == 1 && h == 0 && g == 0)) begin
        apb_ps = APS[a]; feat_reset(0); n = (sh ? 6 : 50) * LINES; rx_source(HPS[h], n, 1);
        unit_en(1, 1 << C_AUTO); wait_apb(20); drx.master = 1; drx.run = 1;
        got = 0; zeros = 0; bad = 0; t_end = $time + longint'(n / LINES + 20) * 16 * HPS[h] * TM_PS / 1000;
        apb_hold = (g == 0);
        while (got < n && $time < t_end) begin
          rd32(U(1, R_DATA), v);
          if (v == 0) zeros++; else begin if (v !== seqno(got)) begin bad++; if (bad <= 2) $display("  blind read %0d: word %0d, expected %0d", got, v, seqno(got)); end got++; end
          if (g == 2) wait_apb(rnd(4));
        end
        apb_hold = 0; rd32(U(1, R_STS), v);
        check(bad == 0 && got == n, $sformatf("O52-1 apb %0d ps, half period %0d, gap %0d: %0d of %0d words, %0d out of order", APS[a], HPS[h], g, got, n, bad));
        if (!sh) check(zeros >= 50, $sformatf("O52-2 apb %0d ps, half period %0d, gap %0d: %0d reads of an empty FIFO", APS[a], HPS[h], g, zeros));
        unit_dis(1); drx.run = 0;
      end
      apb_ps = aps0;
      if (!sh) begin
        // ---- level and order of a stopped unit, data and status reads mixed without idle cycles
        for (int k = 0; k < 3; k++) begin
          feat_reset(0); rx_fill((k == 0) ? DEPTH - 1 : (k == 1) ? DEPTH / 2 : 1, lvl); exp_n = lvl; got = 0; bad = 0; bflag = 0;
          apb_hold = 1;
          for (int i = 0; i < 4 * lvl + 20; i++) begin
            if (k == 0 ? (i % 2 == 0) : (rnd(3) != 0)) begin
              rd32(U(1, R_DATA), v);
              if (exp_n > 0) begin if (v !== seqno(got)) bad++; got++; exp_n--; end else if (v !== 32'h0) bad++;
            end else begin
              rd32(U(1, R_STS), v); if (v[27:16] != exp_n || v[1] != (exp_n == 0)) bflag++;
            end
          end
          apb_hold = 0; rd32(U(1, R_STS), v);
          check(bflag == 0, $sformatf("O52-3 fill %0d: %0d wrong level or empty values right after a read", lvl, bflag));
          check(bad == 0 && exp_n == 0 && v[27:16] == 0, $sformatf("O52-4 fill %0d: %0d wrong words, %0d words left", lvl, bad, exp_n));
        end
        // ---- flush, soft reset or line register write right behind a read
        for (int k = 0; k < 3; k++) for (int d = 0; d < 4; d++) if (k != 2 || LINE_EN != 0) begin
          feat_reset(0); rx_fill(2, lvl);
          apb_hold = (d == 0); rd32(U(1, R_DATA), v); apb_hold = 0; bad = (v !== seqno(0));
          if (d > 1) wait_apb(d - 1);
          case (k)
            0: wr32(U(1, R_CTRL), 32'h4);
            1: wr32(R_GCTRL, 32'h1);
            default: wr32(U(1, R_LINE), 32'hF);
          endcase
          rd32(U(1, R_STS), v); if (v[27:16] != 0 || !v[1]) bad++;
          rd32(U(1, R_DATA), v); if (v !== 32'h0) bad++;
          wait_busy(1, 0); wait_apb(10); rd32(U(1, R_STS), v); if (v[27:16] != 0 || !v[1]) bad++;
          check(bad == 0, $sformatf("O52-7 %s, distance %0d: %0d wrong values", (k == 0) ? "flush" : (k == 1) ? "soft reset" : "line write", d, bad));
          rx_fill(2, lvl); bad = 0; apb_hold = 1;
          for (int i = 0; i < lvl; i++) begin rd32(U(1, R_DATA), v); if (v !== seqno(i)) bad++; end
          apb_hold = 0; rd32(U(1, R_STS), v);
          check(bad == 0 && v[27:16] == 0, $sformatf("O52-8 %s, distance %0d: %0d of %0d words wrong afterwards", (k == 0) ? "flush" : (k == 1) ? "soft reset" : "line write", d, bad, lvl));
        end
        // ---- DMA controller: the smallest reaction time, bursts of the watermark size
        if (DMA_EN != 0) for (int wm = 1; wm <= 2; wm++) for (int d = 0; d < 3; d++) begin
          feat_reset(0); n = 40 * LINES; rx_source(5, n, wm);
          dma_en_rx = 1; unit_en(1, (1 << C_AUTO) | (1 << C_DMA)); wait_apb(20); drx.master = 1; drx.run = 1;
          got = 0; zeros = 0; bad = 0; nrd = 0; t_end = $time + longint'(n / LINES + 20) * 16 * 5 * TM_PS / 1000;
          while (got < n && $time < t_end) begin
            @(posedge clk_apb); #1;
            if (dma_rx_req || dma_rx_single) begin
              nrd = dma_rx_req ? wm : 1; single_hit |= !dma_rx_req;
              dma_rx_ack = 1;
              for (int i = 0; i < nrd; i++) begin
                apb_hold = (i < nrd - 1); rd32(U(1, R_DATA), v);
                if (v == 0) zeros++; else begin if (v !== seqno(got)) bad++; got++; end
              end
              if (d > 0) begin repeat (d) @(posedge clk_apb); #1; end
              dma_rx_ack = 0;
            end
          end
          check(got == n && bad == 0 && zeros == 0, $sformatf("O52-9 watermark %0d, acknowledge %0d cycles longer: %0d of %0d words, %0d wrong, %0d reads of an empty FIFO", wm, d, got, n, bad, zeros));
          wr32(U(1, R_CTRL), 0); dma_en_rx = 0; drx.run = 0; wait_apb(8);
        end
        // ---- processor reads around the arrival of the next words, one word left in the FIFO, watermark one more than arrive
        if (DMA_EN != 0) begin
          apb_ps = 13000; feat_reset(0); n = 420 * LINES; rx_source(4, n, LINES + 1); dma_en_rx = 1;
          unit_en(1, (1 << C_AUTO) | (1 << C_DMA)); wait_apb(20); drx.master = 1; drx.run = 1; bad = 0; got = 0; o_rise = 0; bflag = 0;
          for (int i = 0; i < 400; i++) begin
            wait_apb(6); #1; if (dma_rx_req) begin dma_rx_ack = 1; wait_apb(3); #1; dma_rx_ack = 0; end
            rd32(U(1, R_STS), v); lvl = v[27:16];
            while (lvl > 1) begin rd32(U(1, R_DATA), v); lvl--; end
            wait_apb(4); #1; if (dma_rx_req) begin dma_rx_ack = 1; wait_apb(3); #1; dma_rx_ack = 0; end
            wait_apb(rnd(50)); o_rise = 0; o_arm = 1; rd32(U(1, R_DATA), v); wait_apb(2); #1; o_arm = 0;
            if (o_rise) begin                                                 // new request behind the read: its words must be there
              got++; for (int k = 0; k <= LINES; k++) begin rd32(U(1, R_DATA), v); if (v == 0) bad++; end
            end else if (!dma_rx_req) begin rd32(U(1, R_STS), v); if (v[27:16] == LINES) bflag++; end
          end
          check(bad == 0, $sformatf("O52-10 request behind a processor read: %0d requests, %0d words missing", got, bad));
          check(bflag >= 8, $sformatf("O52-10 %0d reads next to the arrival of a word, so the case was reached", bflag));
          wr32(U(1, R_CTRL), 0); dma_en_rx = 0; drx.run = 0; wait_apb(8); apb_ps = aps0;
        end
      end
    end
    if (TX_EN != 0 && !sh) begin
      for (int k = 0; k < 2; k++) begin
        feat_reset(0); cfg_unit(0, 1, 2, 8, 8, 0, 0, 32'hFFFFFFFF, 2, 0, 1, 0, 1, 1); exp_n = 0; bflag = 0;
        apb_hold = 1;
        for (int i = 0; exp_n < tot || i < 2 * tot; i++) begin
          if (k == 0 ? (i % 2 == 0) : (rnd(3) != 0)) begin wr32(U(0, R_DATA), (exp_n < tot) ? seqno(exp_n) : 32'hEE); if (exp_n < tot) exp_n++; end
          else begin rd32(U(0, R_STS), v); if (v[27:16] != exp_n || v[1] != (exp_n == 0) || v[2] != (exp_n == tot)) bflag++; end
        end
        apb_hold = 0; rd32(U(0, R_STS), v);
        check(bflag == 0 && v[27:16] == tot, $sformatf("O52-5 pattern %0d: %0d wrong level or flag values right after a write, level %0d", k, bflag, v[27:16]));
        dev_cfg(0, 1, 2, 8, 8, 0, 1, 0, 1, 32'hFFFFFFFF); dtx.cap_en = 1; dtx.div = 4; dtx.hp_ps = 4 * TM_PS;
        if (MASTER_EN == 0) dtx.master = 1; else wr32(U(0, R_CLK), 4);
        dtx.run = 1; unit_en(0, (MASTER_EN != 0) ? 1 << C_ROLE : 0); wait_m(64 * (DEPTH + 6) + 200);
        while (dtx.cap_val.size() > 0 && dtx.cap_val[0] === 32'h0) void'(dtx.cap_val.pop_front());   // frames before the unit starts
        bad = 0; for (int i = 0; i < tot; i++) if (dtx.cap_val.size() <= i || dtx.cap_val[i] !== seqno(i)) bad++;
        check(bad == 0, $sformatf("O52-6 pattern %0d: %0d of %0d words wrong on the lines", k, bad, tot));
        wr32(U(0, R_CTRL), 0); dtx.run = 0; wait_m(20);
      end
    end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-063  Underrun and overrun in the last frame of a unit that is stopping
Priority            : 1 (wrong data on the line: old content of the FIFO memory, BUG-019)
Purpose             : a unit with auto restart off that is disabled inside a frame sends zeros in every slot without a word, and
                      stores no word of that frame after an overrun
Requirements        : REQ-FUNC-014, REQ-FUNC-015, REQ-FUNC-026, REQ-FUNC-027, ERR-001, ERR-003
Configuration       : every build; slave and, when built, master; 2 slots, and 4 slots with full and partial slot masks when built;
                      data width 16 and 13 in slots of 16 bits
Software flow       : transmit: 1 fill the FIFO with nonzero words and flush; 2 write too few words; 3 enable; 4 poll the level until the
                      last word is taken, clear the enable at once; 5 poll busy, read the raw causes.
                      receive: 1 enable; 2 poll the level until the FIFO is full; 3 clear the enable in the next frame; 4 poll the overrun
                      cause, read one word of each line; 5 poll busy, read level and words
Stimulus            : numbered words; bit clock = master clock / 8, or / 12 with a synchronizer depth of 3 (DEC-031)
Checks
  O63-1 the words that were written leave in order                             (REQ-FUNC-012)
  O63-2 every later slot is zero, at least one slot was looked at              (REQ-FUNC-014)
  O63-3 the underrun cause is set                                              (ERR-001)
  O63-4 the unit was still busy after the enable was cleared, so the case was reached (REQ-FUNC-026)
  O63-5 busy falls after the last frame                                        (REQ-FUNC-027)
  O63-6 receive: overrun cause set while the unit stops                        (ERR-003)
  O63-7 receive: no word of the frame is stored after the overrun              (REQ-FUNC-015)
  O63-8 receive: the words in the FIFO are the words before the overrun, in order
Expected end state  : both units off, FIFOs empty
Defect targeted     : BUG-019; injected bug M75
Oracle              : word numbers of this file; models MDL-07 and MDL-08 judge every cycle
Replay              : verificationbuild.sh o --group=O ; Vtb_i2s +TEST=T063 +SEED=1
Waveform            : +TEST=T063 +SHORT +VCD=<file> runs one transmit case of a slave with 2 slots
--------------------------------------------------------------------------------------- */
task automatic t_stop_empty();
  int hp, ns, dw, nw, en, bad, nz, lvl, t, ctl; logic [31:0] v, m, w; bit sh;
  begin
    // slave ratio: 8 with a synchronizer depth of 2; a depth of 3 needs at least 10 (DEC-031), 12 as in TEST-004
    hp = (SYNC_DEPTH > 2) ? 6 : 4;
    begin_test("TEST-063 underrun and overrun while a unit stops", "BUG-019 REQ-FUNC-014 REQ-FUNC-015 REQ-FUNC-027");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin();
    for (int ro = 0; ro < ((MASTER_EN != 0) ? 2 : 1); ro++) for (int c = 0; c < 6; c++) if (!sh || (ro == 0 && c == 1)) begin
      // c: 0, 1 two slots; 2 to 5 four slots (custom TDM format, only when built)
      if (c >= 2 && (FMT_EXT_EN == 0 || MAX_SLOTS < 4)) continue;
      ns = (c < 2) ? 2 : 4; dw = c[0] ? 13 : 16; ctl = ro ? (1 << C_ROLE) : 0;
      m = (c < 2) ? 32'h3 : (c == 4) ? 32'hA : (c == 5) ? 32'hD : 32'hF; en = popc(m, ns);
      if (TX_EN != 0) begin
        // words of each line: the last frame gets one word less than it needs, or three less with 4 enabled slots
        nw = en + ((c == 3) ? 1 : en - 1);
        feat_reset(0); cfg_unit(0, (ns == 2) ? 1 : 5, ns, 16, dw, 0, 0, m, 4, 0, 1, 0, 1, 1);
        for (int i = 0; i < DEPTH * LINES; i++) wr32(U(0, R_DATA), 32'hFFFF_FFFF);
        flush_unit(0);
        if (nw > DEPTH) nw = en - 1;
        for (int i = 0; i < nw * LINES; i++) wr32(U(0, R_DATA), seqno(i));
        dev_cfg(0, (ns == 2) ? 1 : 5, ns, 16, dw, 0, 1, 0, 1, m);
        dtx.cap_en = 1; dtx.master = !ro; dtx.div = 4; dtx.hp_ps = hp * TM_PS; dtx.cap_limit = nw * LINES;
        wr32(R_IRAW, 32'h1FF);
        if (ro) begin dtx.run = 1; unit_en(0, ctl); end else begin unit_en(0, ctl); wait_apb(20); dtx.run = 1; end
        t = 0; v = 32'h1; while (v[27:16] != 0 || t == 0) begin rd32(U(0, R_STS), v); t++; if (t > 20000) break; end
        dtx.chk_en = 0; wr32(U(0, R_CTRL), ctl); rd32(U(0, R_STS), v);
        check(v[0] === 1'b1, $sformatf("O63-4 transmit, role %0d, case %0d: the unit is busy after the disable", ro, c));
        t = 0; while (v[0] && t < 4000) begin rd32(U(0, R_STS), v); t++; wait_m(4); end
        check(!v[0], $sformatf("O63-5 transmit, role %0d, case %0d: busy falls", ro, c));
        wait_m(40); dtx.run = 0; bad = 0; nz = 0;
        for (int i = 0; i < nw * LINES; i++) if (dtx.cap_val.size() <= i || dtx.cap_val[i] !== exp_tx(seqno(i), 0, 0, 0, dw)) bad++;
        for (int i = nw * LINES; i < dtx.cap_val.size(); i++) if (dtx.cap_val[i] !== 32'h0) begin nz++; if (nz == 1) $display("  slot %0d: %h", i, dtx.cap_val[i]); end
        check(bad == 0, $sformatf("O63-1 transmit, role %0d, case %0d: %0d of %0d words wrong", ro, c, bad, nw * LINES));
        check(nz == 0 && dtx.cap_val.size() > nw * LINES, $sformatf("O63-2 transmit, role %0d, case %0d: %0d of %0d slots without a word are not zero", ro, c, nz, dtx.cap_val.size() - nw * LINES));
        rd32(R_IRAW, v); check(v[1], $sformatf("O63-3 transmit, role %0d, case %0d: underrun cause", ro, c));
      end
      if (RX_EN != 0 && !sh && (DEPTH % en) == 0) begin
        feat_reset(0); cfg_unit(1, (ns == 2) ? 1 : 5, ns, 16, dw, 0, 0, m, 4, 0, 1, 0, 1, 1);
        dev_cfg(1, (ns == 2) ? 1 : 5, ns, 16, dw, 0, 1, 0, 1, m);
        drx.src_en = 1; drx.master = !ro; drx.div = 4; drx.hp_ps = hp * TM_PS;
        for (int i = 0; i < 4 * DEPTH * LINES; i++) drx.src_q.push_back(seqno(i));
        wr32(R_IRAW, 32'h1FF);
        if (ro) begin drx.run = 1; unit_en(1, ctl); end else begin unit_en(1, ctl); wait_apb(20); drx.run = 1; end
        t = 0; v = 0; while (v[27:16] < DEPTH * LINES && t < 40000) begin rd32(U(1, R_STS), v); t++; end
        // the FIFO is full with the last word of a frame: go on into the next frame, and stop there
        // (up to 3 padding bits of 8 or 12 master clocks are left in the slot)
        wait_m((hp > 4) ? 44 : 20); drx.chk_en = 0; wr32(U(1, R_CTRL), ctl); rd32(U(1, R_STS), v);
        check(v[0] === 1'b1, $sformatf("O63-4 receive, role %0d, case %0d: the unit is busy after the disable", ro, c));
        t = 0; w = 0; while (!w[4] && t < 4000) begin rd32(R_IRAW, w); t++; end
        check(w[4], $sformatf("O63-6 receive, role %0d, case %0d: overrun cause while the unit stops", ro, c));
        bad = 0; for (int i = 0; i < LINES; i++) begin rd32(U(1, R_DATA), w); if (w !== seqno(i)) bad++; end
        t = 0; rd32(U(1, R_STS), v); while (v[0] && t < 4000) begin wait_m(4); rd32(U(1, R_STS), v); t++; end
        check(!v[0], $sformatf("O63-5 receive, role %0d, case %0d: busy falls", ro, c));
        wait_apb(20); rd32(U(1, R_STS), v); lvl = v[27:16]; drx.run = 0;
        check(lvl == (DEPTH - 1) * LINES, $sformatf("O63-7 receive, role %0d, case %0d: level %0d, expected %0d", ro, c, lvl, (DEPTH - 1) * LINES));
        for (int i = LINES; i < DEPTH * LINES; i++) begin rd32(U(1, R_DATA), w); if (w !== seqno(i)) bad++; end
        check(bad == 0, $sformatf("O63-8 receive, role %0d, case %0d: %0d words wrong", ro, c, bad));
      end
    end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-064  Recovery after a reset of one clock domain alone
Priority            : 1 (a unit that stays unusable or shifts words after a partial reset of the SoC, BUG-024)
Purpose             : after a reset of the APB domain alone or of the master clock domain alone, the software sequence of section 7.2
                      brings the IP back to normal operation
Requirements        : REQ-RESET-001, REQ-RESET-002, REQ-FUNC-025, REQ-CDC-001 to REQ-CDC-004, DEC-007
Configuration       : every build; I2S format, 2 slots of 16 bits; slave and, when built, master
Software flow       : 1 traffic in every built unit; 2 zero to three more flushes, so the toggles of the event crossings have both values;
                      3 in half of the cases both units run while the reset comes; 4 one reset pin low and high again; 5 read the raw
                      causes; 6 clear both unit controls; 7 write the global soft reset, poll it; 8 clear the raw causes; 9 read
                      status and causes twice; 10 the same traffic again, without another hardware reset
Stimulus            : random words; the reset falls 0 to 90 master clocks after the start of the units; a second part sweeps the
                      reset over 80 instants, a quarter of a master clock apart, after a flush request of both units,
                      with and without a complete flush before
Checks
  O64-1 the global soft reset ends                                             (DEC-007)
  O64-2 both FIFOs are empty and both units are idle after it                  (REQ-FUNC-025)
  O64-3 after the clearing no event cause is set, also not later               (section 7.2)
  O64-4 transmit traffic after the recovery: every word in its slot            (REQ-FUNC-012)
  O64-5 receive traffic after the recovery: every word in order                (REQ-FUNC-013)
  O64-7 a reset while a flush is pending: the global soft reset still ends     (DEC-007)
  O64-8 the same: no event cause after the clearing                            (section 7.2)
  O64-9 the same: levels right, the receive unit is not busy                   (REQ-FUNC-025)
  O64-6 the campaign has reached at least one false event, so the case is real (section 7.2; builds with a transmit and a receive unit)
Expected end state  : both units off, FIFOs empty
Defect targeted     : a crossing that keeps an old toggle or pointer after the recovery; injected bug M76
Oracle              : word lists of the traffic scenarios; models MDL-07 and MDL-08 judge from the end of the global soft reset
Replay              : verificationbuild.sh o --group=O ; Vtb_i2s +TEST=T064 +SEED=1
Waveform            : +TEST=T064 +SHORT +VCD=<file> runs one case, a reset of the master clock domain
--------------------------------------------------------------------------------------- */
task automatic t_one_reset();
  int nfalse, t, nhang, nbad, nlev, first; logic [31:0] v, w, lvlc; bit sh; string tg;
  begin
    begin_test("TEST-064 recovery after a reset of one clock domain", "BUG-024 REQ-RESET-001 REQ-RESET-002 REQ-FUNC-025 DEC-007");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin();
    nfalse = 0; lvlc = (32'h1 << I_TXWM) | (32'h1 << I_RXWM);          // causes that follow the level
    for (int dom = 0; dom < 2; dom++) for (int k = 0; k < 8; k++) if (!sh || (dom == 1 && k == 5)) begin
      tg = $sformatf("%s reset alone, case %0d", dom ? "master clock" : "APB", k);
      // traffic before, starting from a normal reset, also in a build without a transmit unit
      hw_reset();
      tx_scn({tg, ": tx before"}, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, k[0], 2, 0, 1, 0, 1, 2, 0, 16);
      keep_rst = 1;
      rx_scn({tg, ": rx before"}, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, k[0], 2, 0, 1, 0, 1, 2, 16);
      for (int i = 0; i < k[2:1]; i++) begin if (TX_EN != 0) flush_unit(0); if (RX_EN != 0) flush_unit(1); end
      wr32(R_IRAW, 32'h1FF); wait_apb(20);
      dtx.chk_en = 0; drx.chk_en = 0; dtx.cap_en = 0;
      if (k[2]) begin
        // running units: a few words are in the transmit FIFO, the devices give the clocks of a slave
        if (TX_EN != 0) begin
          for (int i = 0; i < 2 * LINES; i++) wr32(U(0, R_DATA), rnd32());
          dtx.run = 1; unit_en(0, ((k[0] && MASTER_EN != 0) ? (1 << C_ROLE) : 0) | (1 << C_AUTO));
        end
        if (RX_EN != 0) begin
          for (int i = 0; i < 64; i++) drx.src_q.push_back(rnd32() & 32'hFFFF);
          drx.run = 1; unit_en(1, ((k[0] && MASTER_EN != 0) ? (1 << C_ROLE) : 0) | (1 << C_AUTO));
        end
        wait_m(rnd(90));
      end
      // the reset of one domain
      if (dom) begin @(posedge clk_mclk); #1 rst_n_mclk = 0; wait_m(4); #1 rst_n_mclk = 1; end
      else     begin @(posedge clk_apb);  #1 rst_n_apb = 0;  wait_apb(4); #1 rst_n_apb = 1; end
      wait_apb(12); wait_m(40); wait_apb(12);
      dtx.run = 0; drx.run = 0;
      rd32(R_IRAW, v); w = v & ~lvlc;
      if (!k[2] && w != 0) begin nfalse++; $display("  %s: causes %h although no event happened", tg, w); end
      // the software sequence of section 7.2
      wr32(U(0, R_CTRL), 0); wr32(U(1, R_CTRL), 0);
      wr32(R_GCTRL, 32'h1);
      t = 0; v = 32'h3; while (v[1:0] != 0 && t < 400) begin wait_apb(10); rd32(R_GSTS, v); t++; end
      check(v[1:0] == 0, {"O64-1 ", tg, ": the global soft reset ends"});
      wr32(R_IRAW, 32'h1FF);
      for (int r = 0; r < 2; r++) begin
        for (int u = 0; u < 2; u++) if ((u == 0) ? (TX_EN != 0) : (RX_EN != 0)) begin
          rd32(U(u, R_STS), v);
          check(!v[0] && v[1] && v[27:16] == 0, $sformatf("O64-2 %s: unit %0d idle and empty, read %0d, sts %h", tg, u, r, v));
        end
        rd32(R_IRAW, v); check((v & ~lvlc) == 0, $sformatf("O64-3 %s: no event cause, read %0d, raw %h", tg, r, v));
        wait_m(300); wait_apb(20);
      end
      // traffic without another hardware reset
      t_scn_err = 0; tx_scn({tg, ": tx after"}, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, k[0], 2, 0, 1, 0, 1, 2, 0, 16);
      check(t_scn_err == 0, $sformatf("O64-4 %s: %0d transmitted words wrong", tg, t_scn_err));
      t_scn_err = 0; rx_scn({tg, ": rx after"}, 1, 2, 16, 16, 0, 0, 32'hFFFFFFFF, k[0], 2, 0, 1, 0, 1, 2, 16);
      check(t_scn_err == 0, $sformatf("O64-5 %s: %0d received words wrong", tg, t_scn_err));
      keep_rst = 0;
    end
    // the reset comes while a flush of both units is pending: the time after the request is swept in quarters of a master clock
    // pre = 1: one complete flush before, so the request toggle falls and the reset does not repeat the request by itself
    if (!sh) for (int dom = 0; dom < 2; dom++) for (int pre = 0; pre < 2; pre++) begin
      nhang = 0; nbad = 0; nlev = 0; first = -1;
      for (int o = 0; o < 80; o++) begin
        keep_rst = 0; hw_reset();
        dtx.chk_en = 0; drx.chk_en = 0; dtx.cap_en = 0;
        if (pre != 0) begin if (TX_EN != 0) flush_unit(0); if (RX_EN != 0) flush_unit(1); end
        if (TX_EN != 0) begin wr32(U(0, R_DATA), 32'h11); wr32(U(0, R_CTRL), 32'h4); end
        if (RX_EN != 0) wr32(U(1, R_CTRL), 32'h4);
        #(o * TM_PS * 0.25ps);
        if (dom) begin rst_n_mclk = 0; wait_m(4); #1 rst_n_mclk = 1; end
        else     begin rst_n_apb = 0;  wait_apb(4); #1 rst_n_apb = 1; end
        wait_apb(12); wait_m(40); wait_apb(12);
        wr32(U(0, R_CTRL), 0); wr32(U(1, R_CTRL), 0);
        wr32(R_GCTRL, 32'h1);
        t = 0; v = 32'h3; while (v[1:0] != 0 && t < 200) begin wait_apb(10); rd32(R_GSTS, v); t++; end
        rd32(R_GCTRL, w);
        if (v[1:0] != 0 || w[0]) begin nhang++; if (first < 0) begin first = o; $display("  dom %0d pre %0d offset %0d: gsts %h, gctrl %h after the soft reset", dom, pre, o, v, w); end end
        wr32(R_IRAW, 32'h1FF); wait_m(60); wait_apb(20);
        rd32(R_IRAW, v); if ((v & ~lvlc) != 0) nbad++;
        if (TX_EN != 0) begin
          for (int i = 0; i < 2; i++) wr32(U(0, R_DATA), 32'h22 + i);
          rd32(U(0, R_STS), v); if (v[27:16] != 2) nlev++;
        end
        if (RX_EN != 0) begin rd32(U(1, R_STS), v); if (v[27:16] != 0 || v[0]) nlev++; end
      end
      tg = {dom ? "master clock" : "APB", pre ? ", one flush before," : ", no flush before,"};
      check(nhang == 0, $sformatf("O64-7 %s reset during a flush: the global soft reset does not end at %0d of 80 offsets", tg, nhang));
      check(nbad == 0, $sformatf("O64-8 %s reset during a flush: a cause comes back at %0d of 80 offsets", tg, nbad));
      check(nlev == 0, $sformatf("O64-9 %s reset during a flush: wrong level or busy at %0d of 80 offsets", tg, nlev));
    end
    $display("  false events seen in %0d of 8 cases with stopped units", nfalse);
    if (TX_EN != 0 && RX_EN != 0 && !sh) check(nfalse > 0, "O64-6 at least one false event was reached");
    hw_reset();
    end_test();
  end
endtask
