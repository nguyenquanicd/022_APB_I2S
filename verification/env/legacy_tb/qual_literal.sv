// Literal part of the qualification bench of MDL-08 and MDL-07: known answers, wrong streams and window ends.
// Every pin of the models is driven here from strings and numbers taken from spec.md (figures WF-..., tables) or worked out
// by hand in the comment beside them. The stream maker is not used in this file.
// Source clauses: figures WF-001 to WF-021, sections 6.4, 7.1, 7.2, 10.1, 11.2 to 11.4, REQ-FUNC and REQ-IF as named below.
// Limits: both clocks run with the same period, the master clock edge a little before the APB edge. Other ratios and phases
// are the task of the random part.
`timescale 1ns/1ps
interface lit_dma_if;
  logic clk = 0, rst_n = 0, dma_en = 0, req = 0, single = 0, ack = 0; int wm = 0, cap = 16, lvl_lo = 0, lvl_hi = 0;
  int n_ok[1:10], n_bad[1:10];
endinterface
interface lit_reg_if;
  logic i_clk_apb = 0, i_rst_n_apb = 0, i_clk_mclk = 0, i_rst_n_mclk = 0;
  logic i_apb_psel = 0, i_apb_penable = 0, i_apb_pwrite = 0; logic [15:0] i_apb_paddr = 0; logic [31:0] i_apb_pwdata = 0;
  logic [3:0] i_apb_pstrb = 0; logic [2:0] i_apb_pprot = 0; logic i_protect_en = 1, i_slverr_en = 1;
  logic o_apb_pready = 0, o_apb_pslverr = 0; logic [31:0] o_apb_prdata = 0;
  logic o_bclk_tx = 0, o_bclk_tx_oe = 0, o_ws_tx = 0, o_ws_tx_oe = 0, o_sdo_oe = 0, o_bclk_rx = 0, o_bclk_rx_oe = 0, o_ws_rx = 0, o_ws_rx_oe = 0;
  logic [3:0] o_sdo = 0; logic i_bclk_tx = 0, i_ws_tx = 0, i_bclk_rx = 0, i_ws_rx = 0; logic [3:0] i_sdi = 0;
  logic o_int_i2s = 0, o_int_i2s_tx = 0, o_int_i2s_rx = 0;
endinterface
package qual_score;
  int n = 0, f = 0, known = 0, wrong = 0, ends = 0;
  function automatic void ck(string t, bit good, string i = "");
    n++; if (!good) begin f++; $display("QUAL FAIL %s %s", t, i); end
  endfunction
endpackage
// The tasks are in classes, because Verilator copies a module task to every place of its call.
package lit_pkg;
  import qual_score::*; import i2s_model_pkg::*;
  // ---------------------------------------------------------------- MDL-07
  class lit_dma_c;
  virtual lit_dma_if v; int DIR;
  function new(virtual lit_dma_if v_, int d_); v = v_; DIR = d_; endfunction
  function int tot(); int s; s = 0; for (int i = 1; i <= 10; i++) s += v.n_bad[i]; return s; endfunction
  int b0[1:10], o0[1:10];
  task tick(); #1 v.clk = 1; #1 v.clk = 0; #1; endtask
  function int hx(string s, int i); string c; c = s.substr(i, i); return c.atohex(); endfunction
  // one column of the strings is one clock cycle; lo and hi: level in hexadecimal, capacity 15 unless c is given
  task play(string e, string r, string a, string s, string lo, string hi, int w, int c, bit rst = 0);
    v.rst_n = 0; {v.dma_en, v.req, v.single, v.ack} = 0; v.wm = w; v.cap = c; v.lvl_lo = DIR == 0 ? c : 0; v.lvl_hi = v.lvl_lo; repeat (3) tick();
    for (int i = 1; i <= 10; i++) begin b0[i] = v.n_bad[i]; o0[i] = v.n_ok[i]; end
    if (!rst) begin v.rst_n = 1; repeat (4) tick(); end
    for (int i = 0; i < r.len(); i++) begin
      v.dma_en = e.getc(i) == "1"; v.req = r.getc(i) == "1"; v.ack = a.getc(i) == "1"; v.single = s.getc(i) == "1"; v.lvl_lo = hx(lo, i); v.lvl_hi = hx(hi, i);
      tick();
    end
  endtask
  task ka(string t, int c, string e, string r, string a, string s, string lo, string hi, int w, int cp = 15, bit rst = 0);
    int b; b = tot(); play(e, r, a, s, lo, hi, w, cp, rst); known++;
    ck({"known answer ", t}, tot() == b && v.n_ok[c] > o0[c], $sformatf("bad=%0d decided=%0d", tot() - b, v.n_ok[c] - o0[c]));
  endtask
  // allow: other checks that must also see the same fault
  task bad(string t, int c, int allow, string e, string r, string a, string s, string lo, string hi, int w, int cp = 15, bit rst = 0);
    int o; play(e, r, a, s, lo, hi, w, cp, rst); wrong++; o = 0;
    for (int i = 1; i <= 10; i++) if (i != c && v.n_bad[i] != b0[i] && !allow[i]) o = i;
    ck({"wrong stream ", t}, v.n_bad[c] > b0[c] && o == 0, $sformatf("check %0d failures=%0d, other check=%0d", c, v.n_bad[c] - b0[c], o));
  endtask
  endclass
  // ---------------------------------------------------------------- MDL-08
  class lit_reg_c;
  virtual lit_reg_if v; reg_core core;
  function new(virtual lit_reg_if v_, reg_core c_); v = v_; core = c_; endfunction
  // output pins of the IP and input pins, one entry for each master clock cycle
  typedef struct packed { logic bt, bte, wt, wte; logic [3:0] sdo; logic soe, br, bre, wr, wre; } o_t;
  typedef struct packed { logic b, w; logic [3:0] d; } i_t;
  o_t oq[$], ov = 0; i_t iq[$], iv = 0;
  bit p_use = 0; int p_on = 0, p_off = 0, p_late = 0; logic [1:0] p_m = 0;     // steps in which the interrupt pins are high
  bit itx = 0;                      // the input entries drive the pins of the transmitter
  int rm = 1;                       // APB clock cycles for each master clock cycle
  int t = 0;                        // number of clock steps done
  task step();
    if (oq.size() > 0) ov = oq.pop_front();
    if (iq.size() > 0) iv = iq.pop_front();
    {v.o_bclk_tx, v.o_bclk_tx_oe, v.o_ws_tx, v.o_ws_tx_oe, v.o_sdo, v.o_sdo_oe, v.o_bclk_rx, v.o_bclk_rx_oe, v.o_ws_rx, v.o_ws_rx_oe} = ov;
    if (itx) {v.i_bclk_tx, v.i_ws_tx} = {iv.b, iv.w}; else {v.i_bclk_rx, v.i_ws_rx, v.i_sdi} = iv;
    if (p_use) {v.o_int_i2s, v.o_int_i2s_tx, v.o_int_i2s_rx} = {t >= p_on + p_late && t < p_off, t >= p_on && t < p_off && p_m[1], t >= p_on && t < p_off && p_m[0]};
    #1 if (t % rm == 0) v.i_clk_mclk = 1; #1 v.i_clk_apb = 1; #1 v.i_clk_mclk = 0; v.i_clk_apb = 0; #1 t++;
  endtask
  task steps(int n); repeat (n) step(); endtask
  task until_t(int x); while (t < x) step(); endtask
  int b0[1:18], o0[1:18];
  task clr();
    oq.delete(); iq.delete(); ov = 0; iv = 0; p_use = 0; rm = 1; itx = 0; {v.i_bclk_tx, v.i_ws_tx} = 0; {v.o_int_i2s, v.o_int_i2s_tx, v.o_int_i2s_rx} = 0; v.i_protect_en = 1; v.i_slverr_en = 1;
    {v.i_apb_psel, v.i_apb_penable, v.o_apb_pready, v.o_apb_pslverr} = 0; v.i_rst_n_apb = 0; v.i_rst_n_mclk = 0; steps(3); v.i_rst_n_apb = 1; v.i_rst_n_mclk = 1; steps(4);
    for (int i = 1; i <= 18; i++) begin b0[i] = core.n_bad[i]; o0[i] = core.n_ok[i]; end
  endtask
  // APB4 transfer with the timing of WF-001 (one wait state) or WF-002 (rejected: no wait state). r: read data of the IP.
  // The register event is in the second step. late, early, err: faults of the answer.
  task acc(bit w, logic [15:0] a, logic [31:0] d, logic [31:0] r, logic [3:0] s = 15, logic [2:0] p = 0, bit rej = 0, bit early = 0, bit late = 0, bit err = 0);
    v.i_apb_psel = 1; v.i_apb_penable = 0; v.i_apb_pwrite = w; v.i_apb_paddr = a; v.i_apb_pwdata = d; v.i_apb_pstrb = w ? s : 0; v.i_apb_pprot = p; v.o_apb_pready = 0; v.o_apb_pslverr = 0;
    step(); v.i_apb_penable = 1;
    if (rej) begin v.o_apb_pready = !late; v.o_apb_pslverr = !err; step(); if (late) begin v.o_apb_pready = 1; step(); end end
    else begin
      v.o_apb_pready = early; step();
      if (!early) begin if (late) step(); v.o_apb_pready = 1; v.o_apb_pslverr = err; v.o_apb_prdata = r; step(); end
    end
    v.i_apb_psel = 0; v.i_apb_penable = 0; v.o_apb_pready = 0;
  endtask
  task wr(logic [15:0] a, logic [31:0] d); acc(1, a, d, 0); endtask
  task rd(logic [15:0] a, logic [31:0] r); acc(0, a, 0, r); endtask
  // cells of the transmitter as master: ws, data (hexadecimal digit, one bit for each line) and output enable of each bit clock.
  // The bit clock has its launch edge at the start of the cell and the other edge after hp cycles.
  task txc(string ws, string d, string oe, int hp = 2, bit bpol = 0);
    o_t vv; string c;
    for (int i = 0; i < ws.len(); i++) begin
      vv = 0; c = d.substr(i, i); vv.bte = 1; vv.wte = 1; vv.wt = ws.getc(i) == "1"; vv.sdo = 4'(c.atohex()); vv.soe = oe.getc(i) == "1";
      vv.bt = bpol; repeat (hp) oq.push_back(vv); vv.bt = !bpol; repeat (hp) oq.push_back(vv);
    end
  endtask
  // cells of a receiver as slave: bit clock of 2 * half master clock cycles, launch edge at the start of the cell
  task rxc(string ws, string d, int half = 4);
    i_t vv; string c;
    for (int i = 0; i < ws.len(); i++) begin
      c = d.substr(i, i); vv.w = ws.getc(i) == "1"; vv.d = 4'(c.atohex());
      vv.b = 0; repeat (half) iq.push_back(vv); vv.b = 1; repeat (half) iq.push_back(vv);
    end
  endtask
  function string rep(string c, int n); string s; s = ""; repeat (n) s = {s, c}; return s; endfunction
  task drain(); while (oq.size() > 0 || iq.size() > 0) step(); steps(2); endtask
  // transmitter as master: configuration, words, enable, then the cells after 8 cycles (WF-008: enable to clock output 8 cycles)
  task tx(logic [31:0] ctrl, logic [31:0] frame, logic [31:0] w[], string ws, string d, string oe, int div = 2, int hp = 2, logic [31:0] mask = '1);
    clr(); wr(16'h104, frame); wr(16'h10C, div); wr(16'h110, mask); foreach (w[i]) wr(16'h11C, w[i]); wr(16'h100, ctrl | 1); steps(8); txc(ws, d, oe, hp); drain();
  endtask
  // receiver as slave: configuration, enable, 40 cycles for the start, then the cells
  task rx(logic [31:0] ctrl, logic [31:0] frame, string ws, string d, logic [31:0] mask = '1, logic [31:0] sil = 0);
    clr(); wr(16'h204, frame); wr(16'h210, mask); wr(16'h228, sil); iv.w = ws.getc(0) == "1"; wr(16'h200, ctrl | 1); steps(40); rxc(ws, d); drain(); steps(30);
  endtask
  function int nbad(); return core.total_bad(); endfunction
  function int nb0(); int s; s = 0; foreach (b0[i]) s += b0[i]; return s; endfunction
  function void ka(string t, int c);         // no failure, and the check has decided at least once
    known++; ck({"known answer ", t}, nbad() == nb0() && core.n_ok[c] > o0[c], $sformatf("bad=%0d decided=%0d", nbad() - nb0(), core.n_ok[c] - o0[c]));
  endfunction
  function void bad(string t, int c, int allow = 0);
    int o; o = 0; wrong++;
    for (int i = 1; i <= 18; i++) if (i != c && core.n_bad[i] != b0[i] && !allow[i]) o = i;
    ck({"wrong stream ", t}, core.n_bad[c] > b0[c] && o == 0, $sformatf("check %0d failures=%0d, other check=%0d", c, core.n_bad[c] - b0[c], o));
  endfunction

  // WF-015 with the cause tx_und: injection, clear while the injection bit is still high. x: step of the register event of the
  // injection. The injection register changes at the edge x, raw at x + 1, the pin at x + 2: it is sampled high in step x + 3.
  // The clear with its event in step y changes raw at the edge y and the pin at y + 1: it is sampled low in step y + 2.
  // fault 1: v.o_int_i2s one cycle late, 2: v.o_int_i2s_tx stays low, 3: v.o_int_i2s_rx follows the transmit cause
  task irq15(int fault);
    clr(); p_use = 1; p_on = 1 << 30; p_off = 1 << 30; p_late = fault == 1; p_m = fault == 2 ? 2'b00 : fault == 3 ? 2'b11 : 2'b10;
    wr(16'h14, 2); p_on = t + 4; wr(16'h18, 2); steps(5); rd(16'h1C, 32'h2); p_off = t + 3; wr(16'h10, 2); steps(5); rd(16'h1C, 0); rd(16'h10, 32'h1); wr(16'h18, 0); steps(3); p_use = 0;
  endtask
  // Start of a slave on a bit clock that stands still. Preset 1, 2 slots of 32 bits (reset values), bit clock of 18 cycles, words w.
  // The bit clock is high and the frame sync 0 (active) at the enable. pre = 1: 40 cycles later the frame sync is 1 for 18 cycles
  // without a bit clock edge, then it falls together with the first launch edge: an edge after the load (10.1, ENUM_ST_ARM).
  // pre = 0: it stays 0, that is no edge, and the first frame is the one of cell 64. Cell 0 is the bit before slot 0.
  // Transmitter: the data follows the launch edge after 4 cycles; the words start with the first frame that is taken. zero: only zeros.
  task slave1(int u, bit pre, int cells, bit zero = 0);
    logic [31:0] w[4]; i_t vi; o_t vo; int k, f0;
    w = '{32'hC3A5_0F81, 32'h5A3C_7EE7, 32'h8001_F00D, 32'h1234_5679}; f0 = pre ? 0 : 64;
    clr(); itx = u == 0; iv.b = 1; iv.w = 0; steps(2);
    if (u == 0) foreach (w[i]) wr(16'h11C, w[i]);
    wr(u == 0 ? 16'h100 : 16'h200, 1); ov.soe = u == 0; steps(40);
    vi = 0; vi.b = 1; vi.w = 1; vo = 0; vo.soe = u == 0;
    if (pre) repeat (18) begin iq.push_back(vi); oq.push_back(vo); end
    repeat (4) oq.push_back(vo);
    for (int i = 0; i < cells; i++) begin
      k = i - 1; vi.w = i % 64 >= 32; vi.d = 0; vi.d[0] = k >= 0 && w[(k / 32) % 4][31 - k % 32];
      vi.b = 0; repeat (9) iq.push_back(vi); vi.b = 1; repeat (9) iq.push_back(vi);
      k = i - 1 - f0; vo.sdo = 0; vo.sdo[0] = k >= 0 && !zero && w[(k / 32) % 4][31 - k % 32]; if (u == 0) repeat (18) oq.push_back(vo);
    end
    if (u == 1) oq.delete();
    drain(); steps(30);
  endtask
  // Receive FIFO of 16 words, slave with a bit clock of 32 cycles: x is the step of the last sample edge of word 17, the next launch
  // edge comes 16 cycles later. The raw causes are read k cycles after x with the value v (rx_ovr is bit 4) and cleared if clear = 1.
  task ovr17(int k, logic [31:0] v_, bit clear);
    string d; int x;
    clr(); wr(16'h204, FR); iv.w = 1; wr(16'h200, 1); steps(40); d = "1"; repeat (8) d = {d, z8, o8}; d = {d, z8, "11"}; x = t + 137 * 32 + 16;
    rxc(d, rep("0", d.len()), 16); until_t(x + k - 1); rd(16'h10, v_); if (clear) wr(16'h10, 32'h10);
  endtask
  // Auto restart, slave with a bit clock of 64 cycles, 8 frames of two words fill the FIFO. Bit 0 of frame 9 has its launch edge in
  // step x and its sample edge in step x + 32. Two words are read from step x + k on. v_: raw causes in bit 4 of frame 9, l_: level register afterwards.
  task room9(int k, logic [31:0] v_, logic [31:0] l_);
    string d; int x;
    clr(); wr(16'h204, FR); iv.w = 1; wr(16'h200, 32'h81); steps(40); d = "1"; repeat (9) d = {d, z8, o8}; d = {d, "0"}; x = t + 130 * 64;
    rxc(d, rep("0", d.len()), 32); until_t(x + k); rd(16'h21C, 0); rd(16'h21C, 0); until_t(x + 256); rd(16'h10, v_); drain(); steps(30); rd(16'h218, l_); step();
  endtask
  // Global soft reset with both units enabled, one unit on the clock of the other one. Reset values: preset 1, 2 slots of 32 bits,
  // bpol = 0; the words are C3A50F81 and 5A3C7EE7. After the reset the first cell has the frame sync low at once: the pins show
  // no inactive level, and low is the active level of this preset. 10.1 (ENUM_ST_ARM): the unit on the shared clock sees the
  // inactive level while the clock master is in ARM, so it takes this frame. Bit 0 is in cell 1, the last bit of word 1 in cell 32.
  // c 0: receiver on the clock pins of the transmitter, 1: through the loopback, 2: transmitter on the clock of the receiver
  // (divider 4), 3: as 0, but a frame sync starts one cycle before the clock master stops (ASM-028), 4: as 1 with the bit clock and
  // the frame sync of the idle state for 2 cycles. zero: transmitter sends zeros. The step of the first new cell is in xs.
  int xs;
  task cel(int c, bit w, bit d, bit dp, int hp);       // one bit clock; d: data of the bit, dp: of the bit before
    o_t vv; i_t vi; vv = 0; vi = 0; vi.d[0] = c == 0 || c == 3 ? d : 0;
    for (int i = 0; i < 2 * hp; i++) begin
      if (c == 2) begin vv.br = i >= hp; vv.wr = w; vv.bre = 1; vv.wre = 1; vv.sdo[0] = i < 3 ? dp : d; vv.soe = 1; end
      else begin vv.bt = i >= hp; vv.wt = w; vv.bte = c == 0 || c == 3; vv.wte = vv.bte; vv.soe = vv.bte; vv.sdo[0] = c == 1 || c == 4 ? d : 0; end
      oq.push_back(vv); iq.push_back(vi);
    end
  endtask
  task gsr(int c, int cells, bit zero = 0);
    logic [63:0] w; int hp, n, g, x; bit b, bp; o_t vv;
    w = 64'hC3A5_0F81_5A3C_7EE7; hp = c == 2 ? 4 : 1; n = c == 3 ? 64 : 84; g = c == 0 || c == 3 ? 8 : 60;
    clr(); wr(16'h10C, hp); wr(16'h20C, hp);
    if (c == 1 || c == 4) wr(16'h8, 32'h100);
    if (c == 2) begin wr(16'h100, 32'h21); wr(16'h200, 32'h11); end else begin wr(16'h200, 32'h21); wr(16'h100, 32'h91); end
    steps(c == 2 ? 8 : 7); x = t + (n + 1) * 2 * hp + (c == 3 ? 1 : 0);
    cel(c, 1, 0, 0, hp); for (int i = 0; i < n; i++) cel(c, i % 64 >= 32, 0, 0, hp);
    if (c == 3) begin vv = 0; vv.bte = 1; vv.wte = 1; vv.soe = 1; oq.push_back(vv); iq.push_back(0); end
    vv = 0; vv.soe = c == 2; repeat (g) begin oq.push_back(vv); iq.push_back(0); end
    if (c == 4) begin vv.wt = 1; repeat (2) begin oq.push_back(vv); iq.push_back(0); end end
    xs = x + g + (c == 4 ? 2 : 0); bp = 0;
    for (int i = 0; i < cells; i++) begin b = i >= 1 && i <= 64 && !zero && w[64 - i]; cel(c, i % 64 >= 32, b, bp, hp); bp = b; end
    until_t(x - 6); wr(16'h8, c == 1 || c == 4 ? 32'h101 : 32'h1);        // the pins stop 5 cycles after the register event
    if (c == 1 || c == 2 || c == 4) begin until_t(x + 33); wr(16'h11C, w[63:32]); wr(16'h11C, w[31:0]); end
  endtask
  // First start of a receiver on the clock of the transmitter (divider 1, bpol = 0), enabled 60 cycles before it. The pins show no
  // inactive level of the frame sync before the first frame; the words are those of gsr.
  task first1();
    logic [63:0] w; bit b, bp; w = 64'hC3A5_0F81_5A3C_7EE7; bp = 0;
    clr(); wr(16'h10C, 1); wr(16'h200, 32'h21); steps(60); wr(16'h100, 32'h91); steps(7); xs = t;
    for (int i = 0; i < 40; i++) begin b = i >= 1 && w[(64 - i) & 63]; cel(0, i % 64 >= 32, b, bp, 1); bp = b; end
  endtask
  // Master transmitter with bpol = 1 that sends one frame and is stopped; afterwards its bit clock pin has the level lv (ASM-030)
  task stop1(bit lv);
    clr(); wr(16'h104, FR); wr(16'h108, 32'h1201); wr(16'h10C, 2); repeat (2) wr(16'h11C, 32'hFF); wr(16'h100, 32'h11); steps(8);
    txc({"1", z8, o8, "1"}, {"00", o8, o8}, {"11", o8, o8}, 2, 1); oq.push_back(0); if (lv) begin oq[oq.size()-1].bt = 1; end
    steps(8); wr(16'h100, 32'h10); drain(); steps(40);
  endtask
  // Underrun while a flush is pending (REQ-FUNC-027). Preset 1, 2 slots of 16 bits, divider 1 (cell of 2 cycles), empty FIFO.
  // Frame 1 (sync at cell 1) underruns, then 20 idle cells. The flush is written 5 cycles before the frame sync of frame 2 (cell 53);
  // it is pending when slot 0 finds no word (cell 54). n: number of frames that follow the flush on the grid of 32 cells.
  task flush_und(int n);
    int x; string s, l, h;
    l = rep("0", 16); h = rep("1", 16); s = {"1", l, h, rep("1", 20)}; repeat (n) s = {s, l, h}; s = {s, rep("1", 30)};
    clr(); wr(16'h104, 32'h1010_0201); wr(16'h10C, 1); wr(16'h100, 32'h11); steps(8); x = t + 53 * 2;
    txc(s, rep("0", s.len()), rep("1", s.len()), 1); until_t(x - 6); wr(16'h100, 32'h15); drain();
  endtask
  // WF-020: both units as master with the group bit; the clock outputs start 8 cycles after the second enable.
  // sk > 0: receiver sk cycles later, sk < 0: transmitter later
  task group(int sk);
    o_t vv; int a, b;
    clr(); wr(16'h104, FR); wr(16'h204, FR); wr(16'h11C, 0); wr(16'h11C, 0); wr(16'h100, 32'h2011); steps(20); rd(16'hC, 1); wr(16'h200, 32'h2011); steps(7);
    for (int i = 0; i < 40; i++) begin
      vv = 0; a = i - (sk < 0 ? -sk : 0); b = i - (sk > 0 ? sk : 0);
      if (a >= 0) begin vv.bte = 1; vv.wte = 1; vv.soe = 1; vv.bt = a % 4 >= 2; vv.wt = a < 4 || a >= 36; end
      if (b >= 0) begin vv.bre = 1; vv.wre = 1; vv.br = b % 4 >= 2; vv.wr = b < 4 || b >= 36; end
      oq.push_back(vv);
    end
    drain();
  endtask

  // ---------------------------------------------------------------- windows
  // act(w, k, nw): the action of window w with the distance k; nw = 1: the new state is shown, 0: the old state is shown
  localparam logic [31:0] FR = 32'h08080201;            // preset 1 (Philips), 2 slots, 8 bits
  string z8 = "00000000", o8 = "11111111";
  task start_tx(logic [31:0] ctrl, int nw, logic [31:0] mask = '1);
    clr(); wr(16'h104, FR); wr(16'h110, mask); repeat (nw) wr(16'h11C, 32'hFF); wr(16'h100, ctrl | 1); steps(8);
  endtask
  task act(int w, int k, bit nw);
    int x; string d;
    clr();
    case (w)
      0: begin // received word to the level. x: step of the last sample edge of slot 0 (cell 9 of the string, second half)
        wr(16'h204, FR); iv.w = 1; wr(16'h200, 1); steps(40); x = t + 9 * 8 + 4; rxc({"1", z8, "11"}, "00000000000"); until_t(x + k - 1); rd(16'h218, nw ? 32'h0001_0001 : 32'h3);
      end
      1: begin // word sent to the level. x: step of the launch edge of slot 0 (cell 2). Two words in the FIFO
        start_tx(32'h10, 2); x = t + 2 * 4; txc({"1", z8, "1"}, {"00", o8}, {"11", o8}); until_t(x + k - 1); rd(16'h118, nw ? 32'h0001_0001 : 32'h0002_0001);
      end
      2: begin // underrun event to the raw cause. x: launch edge of slot 0 without a word. Raw: tx_wm (level 0 <= 4) and tx_und
        start_tx(32'h10, 0); x = t + 2 * 4; txc({"1", z8, "1"}, {"00", z8}, {"11", o8}); until_t(x + k - 1); rd(16'h10, nw ? 32'h3 : 32'h1);
      end
      3: begin // enable to the clock output of a master, first seen high k steps after the register event (step t + 1)
        repeat (k + 1) oq.push_back(0); txc("1", "0", "1", 2); wr(16'h100, 32'h11); drain();
      end
      4: begin // disable k cycles before the launch edge that would start the frame sync of the next frame (cell 17)
        start_tx(32'h10, 4); x = t + 17 * 4;
        if (nw) begin txc({"1", z8, o8, "1"}, {"00", o8, o8}, {"11", o8, o8}); oq.push_back(0); end else begin txc({"1", z8, o8, "00"}, {"00", o8, o8, "1"}, {"11", o8, o8, "1"}); end
        until_t(x - k - 1); wr(16'h100, 32'h10); drain();
      end
      5, 6: begin // mask (5) or mute (6) written k cycles before the launch edge of the first bit of frame 2 (cell 18)
        start_tx(32'h10, 4); x = t + 18 * 4; d = nw ? z8 : o8; txc({"1", z8, o8, z8, "11"}, {"00", o8, o8, d, "1"}, {"11", o8, o8, o8, "1"});
        until_t(x - k - 1); if (w == 5) wr(16'h110, 32'hFFFF_FFFE); else wr(16'h100, 32'h811); drain();
      end
      7: begin // word written k cycles before the launch edge of slot 0 of frame 2 (cell 18): sent (new) or zeros and underrun (old)
        start_tx(32'h10, 2); x = t + 18 * 4; d = nw ? o8 : z8; txc({"1", z8, o8, z8, "11"}, {"00", o8, o8, d, "1"}, {"11", o8, o8, o8, "1"});
        until_t(x - k - 1); wr(16'h11C, 32'hFF); drain();
      end
      8: begin // clock output low at the end of the last frame to the busy flag. Two words sent, FIFO empty
        start_tx(32'h10, 2); x = t + 18 * 4; txc({"1", z8, o8, "1"}, {"00", o8, o8}, {"11", o8, o8}); oq.push_back(0); steps(8); wr(16'h100, 32'h10);
        until_t(x + k - 1); rd(16'h118, nw ? 32'h2 : 32'h3);
      end
      9: begin // flush of a stopped unit to busy low. x: register event
        wr(16'h11C, 1); x = t + 1; wr(16'h100, 4); until_t(x + k - 1); rd(16'h118, nw ? 32'h2 : 32'h3);
      end
      10: begin // no edge for 256 * 1 cycles to the raw cause hung. x: step of the last edge. Raw: tx_wm and hung
        wr(16'h220, 1); wr(16'h204, FR); iv.w = 1; wr(16'h200, 1); steps(60); iv.b = 1; x = t; until_t(x + k - 1); rd(16'h10, nw ? 32'h41 : 32'h1);
      end
      11: begin // full receive FIFO, read of a word k cycles before the last sample edge of the 17th word: stored (new) or dropped
        wr(16'h204, FR); iv.w = 1; wr(16'h200, 1); steps(40); d = "1"; repeat (8) d = {d, z8, o8}; d = {d, z8, "11"}; x = t + 137 * 8 + 4; rxc(d, rep("0", d.len()));
        until_t(x - k - 1); rd(16'h21C, 0); drain(); steps(40); rd(16'h10, nw ? 32'h9 : 32'h19);
      end
      12: begin // slave enabled k cycles before the frame sync edge: frame taken (new, one word) or not (old)
        wr(16'h204, FR); iv.w = 1; iv.b = 1; repeat (60) iq.push_back(iv); x = t + 60; rxc({z8, "11"}, "0000000000");
        until_t(x - k - 1); wr(16'h200, 1); drain(); steps(30); rd(16'h218, nw ? 32'h0001_0001 : 32'h3);
      end
      13: begin start_tx(32'h10, 2); txc({"1", z8, "1"}, {"00", o8}, {"11", o8}, k); drain(); end    // half period k with divider 2
      14: begin // injection to the pin: the raw bit is set one cycle after the register event (WF-015), the pin one cycle after that
        wr(16'h14, 2); p_m = 2; p_late = 0; p_off = 1 << 30; p_on = t + 1 + k; p_use = 1; wr(16'h18, 2); steps(k + 6);
      end
      15: begin // write into a full transmit FIFO to the pin with only tx_ovr enabled
        repeat (16) wr(16'h11C, 1); wr(16'h14, 4); p_m = 2; p_late = 0; p_off = 1 << 30; p_on = t + 1 + k; p_use = 1; wr(16'h11C, 1); steps(k + 6);
      end
      16: begin // as 9 with an APB clock 8 times faster; the register event is just after a master clock edge
        rm = 8; wr(16'h11C, 1); steps(40); while (t % 8 != 7) step(); x = t + 1; wr(16'h100, 4); until_t(x + k - 1); rd(16'h118, nw ? 32'h2 : 32'h3);
      end
      default: ;
    endcase
    steps(3);
  endtask
  // both ends of a window: the new state is refused at lo - 1 and accepted at lo, the old state is accepted at hi and refused at hi + 1
  task win(string t0, int w, int lo, int hi);
    bit r[4]; int kk[4]; kk[0] = lo - 1; kk[1] = lo; kk[2] = hi; kk[3] = hi + 1;
    for (int i = 0; i < 4; i++) begin act(w, kk[i], i < 2); r[i] = nbad() == nb0(); end
    ends += 4;
    ck({"window ", t0, " lower end"}, !r[0] && r[1], $sformatf("accepted at %0d: %b, at %0d: %b", kk[0], r[0], kk[1], r[1]));
    ck({"window ", t0, " upper end"}, r[2] && !r[3], $sformatf("accepted at %0d: %b, at %0d: %b", kk[2], r[2], kk[3], r[3]));
  endtask
  // one end of a window: k0 refused, k1 accepted
  task win1(string t0, int w, bit nw, int k0, int k1);
    bit a, b;
    act(w, k0, nw); a = nbad() == nb0(); act(w, k1, nw); b = nbad() == nb0(); ends += 2;
    ck({"window ", t0}, !a && b, $sformatf("accepted at %0d: %b, at %0d: %b", k0, a, k1, b));
  endtask
  task sweep(int w, int a, int b);      // for the work on the bench: accepted distances
    for (int nw = 1; nw >= 0; nw--) begin
      bit p, q; string s; s = ""; p = 0;
      for (int k = a; k <= b; k++) begin act(w, k, nw != 0); q = nbad() == nb0(); if (q != p || k == a || k == b) s = {s, $sformatf(" %0d:%0d", k, q)}; p = q; end
      $display("SWEEP %0d new=%0d changes%s", w, nw, s);
    end
  endtask
  endclass
  class lit_cases;
  lit_dma_c dt, dr, da; lit_reg_c r, r4;
  localparam logic [31:0] FR = 32'h08080201;     // preset 1 (Philips), 2 slots of 8 bits, 8 data bits
  string z8 = "00000000", o8 = "11111111";
  `include "qual_cases.svh"
  endclass
endpackage
module lit_dma #(parameter int DIR = 0, DMA_EN = 1, UNIT_EN = 1) ();
  lit_dma_if p ();
  i2s_dma_model #(DIR, DMA_EN, UNIT_EN) m (.clk(p.clk), .rst_n(p.rst_n), .dma_en(p.dma_en), .wm(p.wm), .cap(p.cap), .lvl_lo(p.lvl_lo), .lvl_hi(p.lvl_hi), .lvl_known(1'b1), .req(p.req), .single(p.single), .ack(p.ack));
  always @(negedge p.clk) for (int i = 1; i <= 10; i++) begin p.n_ok[i] = m.n_ok[i]; p.n_bad[i] = m.n_bad[i]; end
  lit_pkg::lit_dma_c c; initial c = new(p, DIR);
endmodule
module lit_reg #(parameter int TX_LINES = 1, RX_LINES = 1) ();
  lit_reg_if p ();
  i2s_reg_model #(.TX_LINES(TX_LINES), .RX_LINES(RX_LINES)) m (
    .i_clk_apb(p.i_clk_apb), .i_rst_n_apb(p.i_rst_n_apb), .i_clk_mclk(p.i_clk_mclk), .i_rst_n_mclk(p.i_rst_n_mclk), .i_apb_psel(p.i_apb_psel), .i_apb_penable(p.i_apb_penable), .i_apb_pwrite(p.i_apb_pwrite), .i_apb_paddr(p.i_apb_paddr), .i_apb_pwdata(p.i_apb_pwdata), .i_apb_pstrb(p.i_apb_pstrb), .i_apb_pprot(p.i_apb_pprot), .i_protect_en(p.i_protect_en), .i_slverr_en(p.i_slverr_en), .o_apb_pready(p.o_apb_pready), .o_apb_pslverr(p.o_apb_pslverr), .o_apb_prdata(p.o_apb_prdata), .o_bclk_tx(p.o_bclk_tx), .o_bclk_tx_oe(p.o_bclk_tx_oe), .o_ws_tx(p.o_ws_tx), .o_ws_tx_oe(p.o_ws_tx_oe), .o_sdo_oe(p.o_sdo_oe), .o_bclk_rx(p.o_bclk_rx), .o_bclk_rx_oe(p.o_bclk_rx_oe), .o_ws_rx(p.o_ws_rx), .o_ws_rx_oe(p.o_ws_rx_oe), .o_sdo(p.o_sdo), .i_bclk_tx(p.i_bclk_tx), .i_ws_tx(p.i_ws_tx), .i_bclk_rx(p.i_bclk_rx), .i_ws_rx(p.i_ws_rx), .i_sdi(p.i_sdi), .o_int_i2s(p.o_int_i2s), .o_int_i2s_tx(p.o_int_i2s_tx), .o_int_i2s_rx(p.o_int_i2s_rx),
    .tx_lvl_lo(), .tx_lvl_hi(), .rx_lvl_lo(), .rx_lvl_hi(), .tx_cap(), .rx_cap(), .tx_wm(), .rx_wm(), .tx_dma_en(), .rx_dma_en(), .tx_lvl_known(), .rx_lvl_known());
  lit_pkg::lit_reg_c c; initial begin #1; c = new(p, m.core); end
endmodule
