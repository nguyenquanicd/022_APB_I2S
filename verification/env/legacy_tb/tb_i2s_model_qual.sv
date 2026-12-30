// Qualification bench of the independent models MDL-08 (i2s_reg_model) and MDL-07 (i2s_dma_model). The design is not used.
// Parts: known answers calculated by hand from the specification, wrong streams (one or more for each check), both ends of
// the windows, correct random streams with random clock ratios and phases in four builds.
`timescale 1ns/1ps
package qual_pkg;
  // list of bus transfers and waits; one process of the rig works it off
  class ops;
    typedef enum int {XFER, APB, MCK, BUSY0, CHECK, LEVEL} k_t;
    typedef struct { k_t k; bit w; logic [15:0] a; logic [31:0] d; logic [3:0] s; logic [2:0] p; logic [31:0] m; int n; string t; } op_t;
    op_t q[$];
    function void x(bit w, logic [15:0] a, logic [31:0] d, logic [3:0] s, logic [2:0] p);
      op_t o; o.k = XFER; o.w = w; o.a = a; o.d = d; o.s = s; o.p = p; q.push_back(o);
    endfunction
    function void wr(logic [15:0] a, logic [31:0] d); x(1, a, d, 4'hF, 0); endfunction
    function void rd(logic [15:0] a); x(0, a, 0, 0, 0); endfunction
    function void apb(int n); op_t o; o.k = APB; o.n = n; q.push_back(o); endfunction
    function void mck(int n); op_t o; o.k = MCK; o.n = n; q.push_back(o); endfunction
    function void busy0(int n); op_t o; o.k = BUSY0; o.n = n; q.push_back(o); endfunction
    // read with a known answer d in the bits m
    function void ck(string t, logic [15:0] a, logic [31:0] d, logic [31:0] m = '1);
      op_t o; o.k = CHECK; o.w = 0; o.a = a; o.d = d; o.m = m; o.s = 0; o.p = 0; o.t = t; q.push_back(o);
    endfunction
  endclass
endpackage
module rig import qual_pkg::*; #(
  parameter int ID = 0, TX_EN = 1, RX_EN = 1, TX_LINES = 1, RX_LINES = 1, DEPTH = 16, MAX_SLOTS = 32, FMT_EXT_EN = 1, PACK_EN = 1,
  parameter int MASTER_EN = 1, ONDEM_EN = 1, TRI_EN = 1, HUNG_EN = 1, DMA_EN = 1, LINE_EN = 1, AUD_EN = 1, LPBK_EN = 1,
  parameter int SYNC_DEPTH = 2
) ();
  logic i_clk_apb = 0, i_rst_n_apb = 0, i_clk_mclk = 0, i_rst_n_mclk = 0;
  logic i_apb_psel = 0, i_apb_penable = 0, i_apb_pwrite = 0; logic [15:0] i_apb_paddr = 0; logic [31:0] i_apb_pwdata = 0;
  logic [3:0] i_apb_pstrb = 0; logic [2:0] i_apb_pprot = 0; logic i_protect_en = 1, i_slverr_en = 1;
  logic o_apb_pready, o_apb_pslverr; logic [31:0] o_apb_prdata;
  logic o_bclk_tx, o_bclk_tx_oe, o_ws_tx, o_ws_tx_oe, o_sdo_oe, o_bclk_rx, o_bclk_rx_oe, o_ws_rx, o_ws_rx_oe; logic [3:0] o_sdo;
  logic i_bclk_tx = 0, i_ws_tx = 0, i_bclk_rx = 0, i_ws_rx = 0; logic [3:0] i_sdi = 0;
  logic o_int_i2s, o_int_i2s_tx, o_int_i2s_rx, o_dma_tx_req, o_dma_tx_single, o_dma_rx_req, o_dma_rx_single; logic i_dma_tx_ack = 0, i_dma_rx_ack = 0;
  real pa = 10, pm = 10; bit apb_stop = 0; bit rest = 0;       // rest: this rig is not used at the moment, clocks off
  always begin wait (!rest); #(pa / 2.0); if (!apb_stop) i_clk_apb = !i_clk_apb; end
  always begin wait (!rest); #(pm / 2.0); i_clk_mclk = !i_clk_mclk; end

  stream_maker #(TX_EN, RX_EN, TX_LINES, RX_LINES, DEPTH, MAX_SLOTS, FMT_EXT_EN, PACK_EN, MASTER_EN, ONDEM_EN, TRI_EN, HUNG_EN, DMA_EN, LINE_EN, AUD_EN, LPBK_EN, SYNC_DEPTH) s (.*);

  // faults on the wires to the models
  logic f_rdy = 0, f_err = 0, f_int = 0, f_itx = 0, f_irx = 0, f_sdo = 0, f_oe = 0, f_bck = 0, f_ws = 0, f_late = 0, f_req = 0, f_sng = 0, f_boe = 0; logic [31:0] f_rd = 0;
  logic rx1b, rx1be, rx1w, rx1we;
  always @(posedge i_clk_mclk) begin rx1b <= o_bclk_rx; rx1be <= o_bclk_rx_oe; rx1w <= o_ws_rx; rx1we <= o_ws_rx_oe; end
  int tl, th, rl, rh, tc, rc, tw, rw; logic td, rd_, tk, rk;
  i2s_reg_model #(TX_EN, RX_EN, TX_LINES, RX_LINES, DEPTH, MAX_SLOTS, FMT_EXT_EN, PACK_EN, MASTER_EN, ONDEM_EN, TRI_EN, HUNG_EN, DMA_EN, LINE_EN, AUD_EN, LPBK_EN, SYNC_DEPTH) m (
    .i_clk_apb, .i_rst_n_apb, .i_clk_mclk, .i_rst_n_mclk, .i_apb_psel, .i_apb_penable, .i_apb_pwrite, .i_apb_paddr, .i_apb_pwdata,
    .i_apb_pstrb, .i_apb_pprot, .o_apb_pready(o_apb_pready ^ f_rdy), .o_apb_pslverr(o_apb_pslverr ^ f_err), .o_apb_prdata(o_apb_prdata ^ f_rd),
    .i_protect_en, .i_slverr_en, .o_bclk_tx(o_bclk_tx ^ f_bck), .o_bclk_tx_oe(o_bclk_tx_oe ^ f_boe), .i_bclk_tx, .o_ws_tx(o_ws_tx ^ f_ws), .o_ws_tx_oe, .i_ws_tx,
    .o_sdo(o_sdo ^ {3'd0, f_sdo}), .o_sdo_oe(o_sdo_oe ^ f_oe), .o_bclk_rx(f_late ? rx1b : o_bclk_rx), .o_bclk_rx_oe(f_late ? rx1be : o_bclk_rx_oe),
    .i_bclk_rx, .o_ws_rx(f_late ? rx1w : o_ws_rx), .o_ws_rx_oe(f_late ? rx1we : o_ws_rx_oe), .i_ws_rx, .i_sdi,
    .o_int_i2s(o_int_i2s ^ f_int), .o_int_i2s_tx(o_int_i2s_tx ^ f_itx), .o_int_i2s_rx(o_int_i2s_rx ^ f_irx),
    .tx_lvl_lo(tl), .tx_lvl_hi(th), .rx_lvl_lo(rl), .rx_lvl_hi(rh), .tx_cap(tc), .rx_cap(rc), .tx_wm(tw), .rx_wm(rw), .tx_dma_en(td), .rx_dma_en(rd_),
    .tx_lvl_known(tk), .rx_lvl_known(rk));
  i2s_dma_model #(0, DMA_EN, TX_EN) dt (.clk(i_clk_apb), .rst_n(i_rst_n_apb), .dma_en(td), .wm(tw), .cap(tc), .lvl_lo(tl), .lvl_hi(th), .lvl_known(tk), .req(o_dma_tx_req ^ f_req), .single(o_dma_tx_single ^ f_sng), .ack(i_dma_tx_ack));
  i2s_dma_model #(1, DMA_EN, RX_EN) dr (.clk(i_clk_apb), .rst_n(i_rst_n_apb), .dma_en(rd_), .wm(rw), .cap(rc), .lvl_lo(rl), .lvl_hi(rh), .lvl_known(rk), .req(o_dma_rx_req), .single(o_dma_rx_single), .ack(i_dma_rx_ack));
  function automatic int bad(); return m.total_bad() + dt.total_bad() + dr.total_bad(); endfunction

  // ---------------------------------------------------------------- APB driver
  bit b2b = 1; logic [31:0] q; bit qe; ops o = new; int go = 0, done = 0; ops::op_t cur; int kn = 0, kf = 0;
  initial forever begin
    wait (go != done);
    while (o.q.size() > 0) begin
      cur = o.q.pop_front();
      if (cur.k == ops::APB) repeat (cur.n) @(posedge i_clk_apb);
      else if (cur.k == ops::MCK) begin repeat (cur.n) @(posedge i_clk_mclk); @(posedge i_clk_apb); end
      else begin
        if (cur.k == ops::BUSY0) begin cur.w = 0; cur.a = 16'h000C; cur.s = 0; cur.p = 0; end
        if (!b2b) repeat ($urandom_range(6)) @(posedge i_clk_apb);
        #0.01; i_apb_psel = 1; i_apb_penable = 0; i_apb_pwrite = cur.w; i_apb_paddr = cur.a; i_apb_pwdata = cur.d; i_apb_pstrb = cur.w ? cur.s : 0; i_apb_pprot = cur.p;
        @(posedge i_clk_apb); #0.01; i_apb_penable = 1;
        do @(posedge i_clk_apb); while (!o_apb_pready);
        q = o_apb_prdata; qe = o_apb_pslverr;
        #0.01; i_apb_psel = 0; i_apb_penable = 0;
        if (cur.k == ops::BUSY0 && q[1:0] != 0 && cur.n > 0) begin cur.n--; o.q.push_front(cur); end
        if (cur.k == ops::CHECK) begin
          kn++;
          if (((q ^ cur.d) & cur.m) != 0) begin kf++; $display("QUAL FAIL %s: read %h expected %h mask %h", cur.t, q, cur.d, cur.m); end
        end
      end
    end
    done = go;
  end
  `define RUN begin go++; wait (done == go); end
  task automatic reset(real p1, real p2);
    pa = p1; pm = p2; cb_on[0] = 0; cb_on[1] = 0; i_rst_n_apb = 0; i_rst_n_mclk = 0; i_apb_psel = 0; i_apb_penable = 0; ackm = 0;
    #(3 * (pa + pm)); @(negedge i_clk_mclk); i_rst_n_mclk = 1; @(negedge i_clk_apb); i_rst_n_apb = 1; repeat (5) @(posedge i_clk_apb); repeat (5) @(posedge i_clk_mclk); @(posedge i_clk_apb);
  endtask
  // ---------------------------------------------------------------- the other device: clock master and data source
  bit cb_on[2]; real cb_h[2]; int cb_err[2]; real cb_d = 0; int cb_gap = 0; int dmode = 0; logic [31:0] dw[$]; bit cb_run[2];
  function automatic void pins(int u, bit b, bit w); if (u == 0) begin i_bclk_tx = b; i_ws_tx = w; end else begin i_bclk_rx = b; i_ws_rx = w; end endfunction
  int dbit = 0;
  function automatic logic [3:0] nd();        // data of the next bit: random, zero or the listed words
    logic [3:0] v; v = 4'($urandom);
    if (dmode == 1) v = 0;
    if (dmode == 2) begin v = 0; if (dw.size() > 0) begin v = {3'd0, dw[0][31-dbit]}; dbit++; if (dbit == dww) begin dbit = 0; void'(dw.pop_front()); end end end
    return v;
  endfunction
  int dww = 8;
  task automatic codec(int u);
    int gap, wc, n, k; bit b, al, act, ex; int alv;
    forever begin
      wait (cb_on[u]);
      cb_run[u] = 1; n = s.c.snap(u).n; b = s.c.snap(u).bpol; alv = int'(s.c.snap(u).alv); wc = 0; k = -3 - $urandom_range(5);
      if ($urandom_range(1) != 0) k = s.c.snap(u).early ? -1 : 0;      // the first frame begins with the first bit clock
      if ($urandom_range(1) != 0) begin pins(u, !b, u == 0 ? i_ws_tx : i_ws_rx); #(3 * pm); pins(u, !b, !alv[0]); end      // idle level high or low
      else pins(u, b, !alv[0]);
      #($urandom_range(3, 40) * pm);
      while (cb_on[u] || (k != 0 && cb_err[u] != 9)) begin
        // k: bit position; the frame sync starts at k = -1 (early) or 0
        if (k == (s.c.snap(u).early ? -1 : 0) || (s.c.snap(u).early && k == n - 1 && cb_on[u] && gap == 0)) begin
          if (cb_err[u] == 2) begin cb_err[u] = 0; wc = 0; end else wc = s.c.snap(u).syncw;
        end
        ex = cb_err[u] == 1 && k == n / 2 + 1 && wc == 0; act = wc > 0 || ex; if (ex) cb_err[u] = 0;
        if (wc > 0) wc--;
        pins(u, b, u == 0 ? i_ws_tx : i_ws_rx); #(cb_d); pins(u, b, act ? alv[0] : !alv[0]);
        if (u == 1 || s.c.snap(1).sh) begin if (k >= 0) i_sdi = nd(); else i_sdi = dmode == 2 ? 0 : 4'($urandom); end
        #(cb_h[u] - cb_d); pins(u, !b, u == 0 ? i_ws_tx : i_ws_rx); #(cb_h[u]);
        k++;
        if (k == n) begin if (gap > 0) begin k = -gap; end else k = 0; gap = cb_gap > 0 ? $urandom_range(cb_gap) : 0; end
      end
      pins(u, b, u == 0 ? i_ws_tx : i_ws_rx); cb_run[u] = 0;
    end
  endtask
  initial begin cb_on[0] = 0; cb_on[1] = 0; cb_h[0] = 40; cb_h[1] = 40; cb_err[0] = 0; cb_err[1] = 0; cb_run[0] = 0; cb_run[1] = 0; fork codec(0); codec(1); join_none end
  // data for a receiver that makes the clock itself
  always @(o_bclk_rx) if (s.c.cf[1].ms && o_bclk_rx == s.c.cf[1].bpol) #0.5 i_sdi = (dmode == 1) ? 0 : 4'($urandom);
  always @(o_bclk_tx) if (s.c.cf[1].sh && s.c.cf[0].ms && o_bclk_tx == s.c.cf[0].bpol) #0.5 i_sdi = (dmode == 1) ? 0 : 4'($urandom);
  // DMA controller
  bit ackm = 0;
  always @(posedge i_clk_apb) if (!i_rst_n_apb) begin i_dma_tx_ack <= 0; i_dma_rx_ack <= 0; end else if (ackm) begin
    if ((o_dma_tx_req || i_dma_tx_ack || $urandom_range(20) == 0) && $urandom_range(3) == 0) i_dma_tx_ack <= !i_dma_tx_ack;
    if ((o_dma_rx_req || i_dma_rx_ack || $urandom_range(20) == 0) && $urandom_range(3) == 0) i_dma_rx_ack <= !i_dma_rx_ack;
  end else begin i_dma_tx_ack <= 0; i_dma_rx_ack <= 0; end

  // ---------------------------------------------------------------- random correct streams
  int runs = 0, st_ok[1:18], st_n = 0;
  function automatic logic [31:0] word(); return $urandom_range(9) == 0 ? 0 : $urandom; endfunction
  function automatic void cfgu(int u, int role, int fmt, int ns, int sw, int dwi, int div, int opt, int bpol);
    logic [15:0] b; int md; b = u == 0 ? 16'h100 : 16'h200;
    o.wr(b + 16'h4, (dwi << 24) | (sw << 16) | (ns << 8) | (((opt >> 5) & 1) << 4) | (((opt >> 6) & 1) << 3) | fmt);
    o.wr(b + 16'h8, (bpol << 12) | (((opt >> 7) & 1) << 9) | (((opt >> 8) & 1) << 8) | $urandom_range(1, sw - 1));
    o.wr(b + 16'hC, div);
  endfunction
  bit trc = 0; string stg = "start"; int hb = 0;
  initial begin trc = $test$plusargs("trace") != 0; $display("rig %0d t0", ID); $fflush(); end
  always begin #100000; if (trc && hb < 40) begin hb++; $display("  %0t rig %0d stage %s ac=%0d mc=%0d psel=%b pen=%b rdy=%b addr=%h q=%h cb=%b%b run=%b%b", $time, ID, stg, m.core.ac, m.core.mc, i_apb_psel, i_apb_penable, o_apb_pready, i_apb_paddr, q, cb_on[0], cb_on[1], cb_run[0], cb_run[1]); $fflush(); end end
  task automatic one(int wild);
    int scen, fmt, ns, sw, dd, div, opt, bp, u, k, nops, w[2]; logic [31:0] c[2]; bit lp; real r; int fl; logic [31:0] ms; int half;
    r = $urandom_range(1000) / 1000.0; pm = 8.0 + $urandom_range(800) / 100.0; pa = pm * (0.2 * $pow(50.0, r));
    reset(pa, pm); #($urandom_range(1000) * pm / 1000.0); @(posedge i_clk_apb);
    s.c.k_lvl = $urandom_range(1, 3); s.c.k_ev = $urandom_range(0, 3); s.c.k_snap = $urandom_range(0, 6); s.c.k_mask = $urandom_range(3, 8); s.c.k_fl = $urandom_range(2, 10);
    stg = "setup"; scen = $urandom_range(5); if (MASTER_EN == 0) scen = 3 + $urandom_range(1);
    fmt = $urandom_range(7); ns = $urandom_range(2) == 0 ? $urandom_range(1, 8) : 2; if (ns > MAX_SLOTS || FMT_EXT_EN == 0) ns = 2; sw = $urandom_range(8, 13); if ($urandom_range(5) == 0) sw = ns <= 2 ? $urandom_range(16, 32) : 16;
    if (ns == 1 && fmt == 4) ns = 2;
    dd = $urandom_range(8, sw); div = $urandom_range(1, 4); bp = $urandom_range(1); opt = $urandom; if ((opt >> 5) & 1) begin if (dd > 16) dd = 16; if (ns & 1) ns++; end
    lp = scen == 5 && TX_EN != 0 && RX_EN != 0; if (scen == 2) div = SYNC_DEPTH + 2 + $urandom_range(2);
    b2b = $urandom_range(1); dmode = $urandom_range(7) == 0 ? 1 : 0; half = (SYNC_DEPTH == 2 ? 4 : 5) + $urandom_range(3);
    cb_h[0] = half * pm * 1.02; cb_h[1] = (half + $urandom_range(2)) * pm * 1.02; cb_d = $urandom_range(2) == 0 ? 0 : $urandom_range(1000) / 1000.0 * (half - 1.7) * pm; cb_gap = $urandom_range(1) * 3;
    if (LINE_EN != 0 && $urandom_range(1) == 0) begin
      if (TX_EN != 0) o.wr(16'h124, $urandom_range(0, 7) << 1 | 1); if (RX_EN != 0) o.wr(16'h224, $urandom_range(0, 7) << 1 | 1);
      o.busy0(200);
    end
    for (u = 0; u < 2; u++) begin
      cfgu(u, 0, fmt, ns, sw, dd, div, opt, bp);
      o.wr(u == 0 ? 16'h114 : 16'h214, $urandom_range(DEPTH)); o.wr(u == 0 ? 16'h110 : 16'h210, $urandom_range(1) ? '1 : ((opt >> 5) & 1) ? '1 : $urandom | 1);
      o.wr(u == 0 ? 16'h120 : 16'h220, $urandom_range(3) == 0 ? 1 : 0);
      fl = $urandom & 16'h1D80; if (((opt >> 5) & 1) == 0 && $urandom_range(3) != 0) fl &= ~16'h400; fl |= $urandom_range(1) << 9; if ($urandom_range(3) == 0) fl |= 16'h40;
      if (u == 0 && $urandom_range(2) != 0) fl &= ~16'h800;
      case (scen) 0: fl |= 16'h10; 1, 5: fl |= u == 0 ? 16'h10 : 16'h20; 2: fl |= u == 1 ? 16'h10 : 16'h20; 3: ; default: fl |= u == 1 ? 16'h20 : 0; endcase
      c[u] = fl;
    end
    if (!(TX_EN != 0 && RX_EN != 0)) begin c[0] &= ~32'h20; c[1] &= ~32'h20; end
    if (scen == 0 && $urandom_range(2) == 0 && TX_EN != 0 && RX_EN != 0) begin c[0] |= 32'h2000; c[1] |= 32'h2000; end
    o.wr(16'h228, $urandom_range(3)); g8 = (32'(lp) << 8) | ($urandom_range(1) << 4); o.wr(16'h8, g8); o.wr(16'h14, $urandom); o.wr(16'h10, 32'h1FF);
    o.wr(16'h100, c[0]); o.wr(16'h200, c[1]);
    if (TX_EN != 0) repeat ($urandom_range(DEPTH * TX_LINES)) o.wr(16'h11C, word());
    `RUN
    // clocks of the other device
    if (scen >= 3 && scen < 5) begin if (scen == 4 || TX_EN != 0) cb_on[0] = 1; cb_on[1] = scen == 3; if (TX_EN == 0) begin cb_on[1] = 1; end end
    `RUN
    ackm = 1;
    if (scen == 2 || scen == 4) begin o.wr(16'h100, c[0] | 1); if (RX_EN != 0) o.wr(16'h200, c[1] | 1); end else begin if (RX_EN != 0) o.wr(16'h200, c[1] | 1); o.wr(16'h100, c[0] | 1); end
    nops = opn + $urandom_range(opn);
    if (trc) begin $display("run rig=%0d %0d scen=%0d fmt=%0d ns=%0d sw=%0d div=%0d pa=%0.2f pm=%0.2f @%0t", ID, runs, scen, fmt, ns, sw, div, pa, pm, $time); $fflush(); end
    stg = "ops"; hb = 0;
    for (k = 0; k < nops; k++) begin
      case ($urandom_range(wild ? 27 + gsr : 20))
        0, 1, 2, 3: if (TX_EN != 0) repeat ($urandom_range(1, 12)) o.wr(16'h11C, word());
        4, 5, 6, 7: if (RX_EN != 0) repeat ($urandom_range(1, 12)) o.rd(16'h21C);
        8, 9: o.rd(16'h118);
        10, 11: o.rd(16'h218);
        12: o.rd(16'h10);
        13: o.rd(16'h1C);
        14: o.wr(16'h10, $urandom);
        15: begin o.wr(16'h118, 32'h30); o.wr(16'h218, 32'h30); end
        16: o.rd(16'hC);
        17: o.mck($urandom_range(300));
        18: begin u = $urandom_range(1); if (((opt >> 5) & 1) == 0) o.wr(u == 0 ? 16'h110 : 16'h210, $urandom | 1); end
        19: if (AUD_EN != 0) begin c[0] ^= 32'h800; o.wr(16'h100, c[0] | 1); end
        20: if (scen >= 3 && scen < 5) begin if ($urandom_range(3) == 0) begin cb_err[0] = $urandom_range(1, 2); if (fmt == 4 || fmt == 1 || fmt == 2 || fmt == 0 || fmt > 5) cb_err[0] = 0; cb_err[1] = cb_err[0]; end end else begin        // rejected transfers: partial strobe, misaligned, non-secure
          o.x(1, 16'h110, $urandom, 4'($urandom_range(14)), 0); o.x($urandom_range(1), 16'h11D, $urandom, 15, 0); o.x($urandom_range(1), 16'h200, 0, 15, 2); end
        21: o.wr(16'h100, c[0] | 1 | 4);
        22: if (RX_EN != 0) o.wr(16'h200, c[1] | 1 | 4);
        23: o.wr(16'h100, c[0] | 1 | 2);
        24: if (RX_EN != 0) o.wr(16'h200, c[1] | 1 | 2);
        25: begin o.wr(16'h100, c[0]); if ($urandom_range(1) == 0) o.mck($urandom_range(200)); o.wr(16'h100, c[0] | 1); end
        26: if (RX_EN != 0) begin o.wr(16'h200, c[1]); if ($urandom_range(1) == 0) o.mck($urandom_range(200)); o.wr(16'h200, c[1] | 1); end
        28: o.wr(16'h8, g8 | 1);                              // global soft reset
        default: begin o.wr(16'h18, 0); o.wr(16'h18, $urandom); end
      endcase
      if (scen == 3 && $urandom_range(15) == 0) begin `RUN cb_on[0] = 0; cb_on[1] = 0; o.mck($urandom_range(700)); `RUN cb_on[0] = TX_EN != 0; cb_on[1] = 1; end   // bit clock stops
      if (k % 4 == 3) begin `RUN if (bad() != b0) break; end
    end
    stg = "stop"; hb = 0;
    if (bad() == b0 && $urandom_range(3) == 0) begin      // no stop: the hardware reset of the next run comes in the middle
      cuts++; runs++; cb_on[0] = 0; cb_on[1] = 0; #0.02; reset(pa, pm); o.rd(16'h118); o.rd(16'h218); o.rd(16'h10); o.rd(16'h100); `RUN
      if (bad() != b0) $display("RANDOM FAIL @%0t rig=%0d run=%0d after the reset", $time, ID, runs);
      wait (!cb_run[0] && !cb_run[1]); return;
    end
    `RUN
    // stop: the unit on the clock of the other one first
    ackm = 0;
    if (scen == 2) begin o.wr(16'h100, c[0]); o.mck(4 * ns * sw * div + 100); end
    o.wr(16'h200, c[1]); o.mck(4 * ns * sw * (scen >= 3 && scen < 5 ? 8 : div) + 100); o.wr(16'h100, c[0]);
    o.mck(5 * ns * sw * (scen >= 3 && scen < 5 ? 10 : div) + 200); o.apb(30); o.rd(16'hC);
    `RUN
    if (q[1:0] != 0) begin o.wr(16'h8, 1); o.mck(60); o.apb(60); end
    o.rd(16'h118); o.rd(16'h218); o.rd(16'h10); if (RX_EN != 0) begin repeat (4) o.rd(16'h21C); end o.rd(16'h118); o.rd(16'h218);
    `RUN
    cb_on[0] = 0; cb_on[1] = 0;
    runs++;
    if (bad() != b0) $display("RANDOM FAIL @%0t rig=%0d run=%0d scen=%0d fmt=%0d ns=%0d sw=%0d dw=%0d div=%0d opt=%h bpol=%0d pa=%0.2f pm=%0.2f half=%0d d=%0.1f wild=%0d c0=%h c1=%h op=%0d lp=%0d", $time, ID, runs, scen, fmt, ns, sw, dd, div, opt[8:0], bp, pa, pm, half, cb_d, wild, c[0], c[1], k, lp);
    stg = "end"; hb = 0; wait (!cb_run[0] && !cb_run[1]);
  endtask
  int b0 = 0, cuts = 0, opn = 12, gsr = 1, g8 = 0;
  initial void'($value$plusargs("gsr=%d", gsr));      // 0: random runs without the global soft reset
  initial void'($value$plusargs("ops=%d", opn));
  // trace for the work on the bench: +trig=<rig> +t0=<ns> +t1=<ns>
  int tr_rig = -1, tr0 = 0, tr1 = 0;
  initial begin void'($value$plusargs("trig=%d", tr_rig)); void'($value$plusargs("t0=%d", tr0)); void'($value$plusargs("t1=%d", tr1)); end
  int stopt = 0; initial begin void'($value$plusargs("stop=%d", stopt)); if (stopt > 0 && ID == 0) begin #(stopt); $display("stopped"); $finish; end end
  initial begin #1; m.core.tag = $sformatf(" [rig %0d]", ID); if (tr_rig == ID || tr_rig == 9) m.core.dbg = 1; end
  if (1) begin : g_trace
    always @(posedge i_clk_mclk) if ((tr_rig == ID || tr_rig == 9) && $time >= tr0 && $time <= tr1) begin
      $display("M%0d %0t mc=%0d | T o %b%b%b i %b%b sdo %h %b fst=%0d bi=%0d z=%b q=%b d=%b n=%0d | mk st=%0d pos=%0d err=%b wc=%0d rc=%0d fl=%b %s || R o %b%b%b i %b%b sdi %h fst=%0d bi=%0d z=%b q=%b n=%0d | mk st=%0d pos=%0d err=%b wc=%0d rc=%0d fl=%b %s",
        ID, $realtime, m.core.mc, o_bclk_tx, o_ws_tx, o_bclk_tx_oe, i_bclk_tx, i_ws_tx, o_sdo, o_sdo_oe, m.core.st[0], m.core.bi[0], m.core.z[0], m.core.ql[0], m.core.dirty[0], m.core.hy[0].size(),
        s.c.st[0], s.c.pos[0], s.c.errp[0], s.c.wc[0], s.c.rc[0], s.c.fl_p[0], m.core.dump(0), o_bclk_rx, o_ws_rx, o_bclk_rx_oe, i_bclk_rx, i_ws_rx, i_sdi, m.core.st[1], m.core.bi[1], m.core.z[1], m.core.ql[1], m.core.hy[1].size(),
        s.c.st[1], s.c.pos[1], s.c.errp[1], s.c.wc[1], s.c.rc[1], s.c.fl_p[1], m.core.dump(1));
    end
    always @(posedge i_clk_apb) if ((tr_rig == ID || tr_rig == 9) && $time >= tr0 && $time <= tr1)
      $display("A%0d %0t ac=%0d rst=%b%b sel=%b%b%b a=%h wd=%h rdy=%b err=%b rd=%h int=%b%b%b en=%h | rlo=%h rhi=%h raw=%h | lvl t[%0d,%0d] mk %0d r[%0d,%0d] mk %0d | dma req=%b%b sng=%b%b ack=%b%b busy=%b%b",
        ID, $realtime, m.core.ac, i_rst_n_apb, i_rst_n_mclk, i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, o_apb_pready, o_apb_pslverr, o_apb_prdata, o_int_i2s, o_int_i2s_tx, o_int_i2s_rx,
        m.core.sh[5][8:0], m.core.r_lo, m.core.r_hi, s.c.raw, m.core.llo(0), m.core.lhi(0), s.c.lvl(0), m.core.llo(1), m.core.lhi(1), s.c.lvl(1), o_dma_tx_req, o_dma_rx_req, o_dma_tx_single, o_dma_rx_single, i_dma_tx_ack, i_dma_rx_ack, s.c.busy(0), s.c.busy(1));
  end
  task automatic randoms(int n, int wild);
    rest = 0; repeat (n) begin b0 = bad(); one(wild); end
    b0 = bad(); rest = 1;
  endtask
  task automatic counts();
    $display("rig %0d: runs=%0d (hardware reset in the middle: %0d) content fallbacks=%0d position fallbacks=%0d branches=%0d", ID, runs, cuts, m.cnt_ql, m.cnt_lost, m.cnt_br);
    for (int i = 1; i <= m.NCHK; i++) $display("  %-60s ok=%0d open=%0d bad=%0d", m.nm[i].substr(0, 59), m.n_ok[i], m.n_open[i], m.n_bad[i]);
    for (int i = 1; i <= dt.NCHK; i++) $display("  tx %-57s ok=%0d open=%0d bad=%0d | rx ok=%0d open=%0d bad=%0d", dt.nm[i].substr(0, 56), dt.n_ok[i], dt.n_open[i], dt.n_bad[i], dr.n_ok[i], dr.n_open[i], dr.n_bad[i]);
  endtask
endmodule

module tb_i2s_model_qual;
  import qual_score::*;
  rig #(.ID(0)) a ();
  rig #(.ID(1), .TX_LINES(4), .RX_LINES(4), .DEPTH(8), .SYNC_DEPTH(3)) b ();
  rig #(.ID(2), .TX_EN(0), .RX_LINES(4), .DEPTH(32), .MASTER_EN(0), .ONDEM_EN(0)) c ();
  rig #(.ID(3), .FMT_EXT_EN(0), .MAX_SLOTS(2), .PACK_EN(0), .MASTER_EN(0), .ONDEM_EN(0), .TRI_EN(0), .HUNG_EN(0), .DMA_EN(0), .DEPTH(4)) d ();
  lit_dma #(0) dt (); lit_dma #(1) dr (); lit_dma #(0, 0, 1) da ();
  lit_reg #() r (); lit_reg #(.TX_LINES(4), .RX_LINES(4)) r4 ();
  int N = 7;
  lit_pkg::lit_cases L;
  initial begin
    int sw;
    void'($value$plusargs("runs=%d", N));
    #2; L = new; L.dt = dt.c; L.dr = dr.c; L.da = da.c; L.r = r.c; L.r4 = r4.c;
    a.rest = 1; b.rest = 1; c.rest = 1; d.rest = 1;
    if ($value$plusargs("sweep=%d", sw)) begin L.sweeps(); $finish; end
    if ($value$plusargs("rig=%d", sw)) begin        // one build alone, for a campaign with many seeds (+verilator+seed+<n>)
      int wi; wi = 1; void'($value$plusargs("wild=%d", wi));
      case (sw) 0: a.randoms(N, wi); 1: b.randoms(N, wi); 2: c.randoms(N, wi); default: d.randoms(N, wi); endcase
      $display("campaign: failures %0d", a.bad() + b.bad() + c.bad() + d.bad()); $finish;
    end
    L.literal_dma(); L.literal_reg(); L.windows();
    if (N > 0) begin
      fork
        begin a.randoms(N, 0); a.randoms(N, 1); end
        begin b.randoms(N, 0); b.randoms(N, 1); end
        begin c.randoms(N, 0); c.randoms(N, 1); end
        begin d.randoms(N, 0); d.randoms(N, 1); end
      join
      a.counts(); b.counts(); c.counts(); d.counts();
      ck("random streams rig 0", a.bad() == 0, $sformatf("%0d", a.bad())); ck("random streams rig 1", b.bad() == 0, $sformatf("%0d", b.bad()));
      ck("random streams rig 2", c.bad() == 0, $sformatf("%0d", c.bad())); ck("random streams rig 3", d.bad() == 0, $sformatf("%0d", d.bad()));
    end
    $display("known answers: MDL-08 and MDL-07 together %0d, wrong streams: %0d, window trials: %0d, random runs: %0d", known, wrong, ends, 8 * N);
    $display("model qualification: checks: %0d failed: %0d", n, f);
    $finish;
  end
endmodule
