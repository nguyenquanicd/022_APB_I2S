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
