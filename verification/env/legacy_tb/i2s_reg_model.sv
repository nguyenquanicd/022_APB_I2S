// MDL-08: independent model of the registers, interrupts, FIFO levels and serial words of the APB I2S IP.
// Source: spec.md sections 3, 6.2, 6.4, 7.2, 7.3, 8, 9, 10.1 to 10.5, 11.2 to 11.4, 12 and the DEC/ASM table of section 20;
//         register table i2s_reg_tab.svh. Written from the specification only.
// Method:
//   APB side: exact, one step for each rising edge of i_clk_apb. A register access takes effect in the first access cycle
//     (WF-001). Pins and read data seen at edge k are compared with the prediction made at edge k-1.
//   Serial side: one follower for each unit (0 transmit, 1 receive) finds bits, slots and frames on the pins. Every open
//     decision (did the FIFO hold the word in time, which mask was taken, did the unit start with this frame) makes a
//     branch: a hypothesis object. Serial data, read data and level reads remove the hypotheses that do not fit.
//     A level is the range over all hypotheses. No hypothesis left = failure.
//   Fallback: ql = content of the FIFO not known (bounds only), F_LOST = frame position not known. Both are counted.
// Limits: see NOTES.md.
`timescale 1ns/1ps
package i2s_model_pkg;
  localparam int INF = 1 << 30;
  // one word or one group of moved words. e: earliest, l: latest time at which the other clock domain sees it.
  // s: clock cycles of the source domain until l is set; s < 0: waits for a release.
  typedef struct { logic [31:0] d; logic [31:0] u; int e; int l; int s; } ent_t;
  typedef struct packed {
    bit ok, ms, sh, ondem, aut, tri_, padz, mono, sext, grp, lpbk, early, alv, bpol, align, pack, crn;
    int syncw, n, nslot, slotw, dataw, div, nl, tmo, nfrm;
    logic [3:0] lm;
  } cfg_t;

  class Hyp;
    ent_t w[$];                       // words in the FIFO, oldest first
    ent_t p[$];                       // moved words that the other domain may not have seen (d = count)
    bit on, fr, take, err, skip, got, half, df, se, sz, zacc;
    int own;                          // expected data output enable: 0, 1, 2 = open
    int mi, errt;
    logic [31:0] mask;
    logic [31:0] cd[4], cu[4];        // current word of each line
    logic [31:0] sm[4], su[4];        // sample of the slot, first bit in bit 31
    logic [31:0] rd, ru;              // prediction of the running data register read
    bit rv;
    int slo, shi;
    function new();
      on = 0; fr = 0; take = 0; err = 0; skip = 0; got = 0; half = 0; df = 0; se = 0; sz = 1; zacc = 0; own = 2; mi = 0;
      errt = 0; mask = '1; rd = 0; ru = 0; rv = 0; slo = 0; shi = 0;
      for (int i = 0; i < 4; i++) begin cd[i] = 0; cu[i] = 0; sm[i] = 0; su[i] = 0; end
    endfunction
    function Hyp dup();
      Hyp x; x = new();
      x.w = w; x.p = p; x.on = on; x.fr = fr; x.take = take; x.err = err; x.skip = skip; x.got = got; x.half = half; x.df = df;
      x.se = se; x.sz = sz; x.zacc = zacc; x.own = own; x.mi = mi; x.errt = errt; x.mask = mask; x.rd = rd; x.ru = ru; x.rv = rv;
      x.slo = slo; x.shi = shi;
      for (int i = 0; i < 4; i++) begin x.cd[i] = cd[i]; x.cu[i] = cu[i]; x.sm[i] = sm[i]; x.su[i] = su[i]; end
      return x;
    endfunction
    function int we(int t);           // words possibly visible at time t
      int n; n = w.size();
      while (n > 0 && w[n-1].e > t) n--;
      return n;
    endfunction
    function int wl(int t);           // words certainly visible at time t
      int n; n = w.size();
      while (n > 0 && w[n-1].l > t) n--;
      return n;
    endfunction
    function int pe(int t);           // moved words possibly not seen yet by the other side
      int n; n = 0;
      foreach (p[i]) if (p[i].l > t) n += int'(p[i].d);
      return n;
    endfunction
    function int pl(int t);           // moved words certainly not seen yet by the other side
      int n; n = 0;
      foreach (p[i]) if (p[i].e > t) n += int'(p[i].d);
      return n;
    endfunction
    function bit same(Hyp o);
      if (on != o.on || fr != o.fr || take != o.take || err != o.err || skip != o.skip || got != o.got || half != o.half ||
          df != o.df || mask != o.mask || zacc != o.zacc || w.size() != o.w.size() || p.size() != o.p.size() || rv != o.rv)
        return 0;
      if (rv && (rd != o.rd || ru != o.ru)) return 0;
      foreach (p[i]) if (p[i].d != o.p[i].d || p[i].e != o.p[i].e || p[i].l != o.p[i].l || p[i].s != o.p[i].s) return 0;
      foreach (w[i]) if (w[i].d != o.w[i].d || w[i].u != o.w[i].u || w[i].e != o.w[i].e || w[i].l != o.w[i].l) return 0;
      if (half) for (int i = 0; i < 4; i++) if (cd[i] != o.cd[i] || cu[i] != o.cu[i]) return 0;
      if (sz != o.sz || own != o.own) return 0;
      if (fr && !sz) for (int i = 0; i < 4; i++) if (sm[i] != o.sm[i] || su[i] != o.su[i]) return 0;   // the word on the line
      return 1;
    endfunction
  endclass
  typedef struct { int e; int l; int s; bit must; bit taint; bit solo; int id; } evt_t;
  // The state and the functions of the model. A class, so that all parameter sets share one compiled copy.
  class reg_core;
  `include "i2s_reg_tab.svh"
  int TX_EN, RX_EN, TX_LINES, RX_LINES, DEPTH, MAX_SLOTS, FMT_EXT_EN, PACK_EN, MASTER_EN, ONDEM_EN, TRI_EN, HUNG_EN, DMA_EN, LINE_EN, AUD_EN, LPBK_EN, SYNC_DEPTH;
  logic i_clk_apb, i_rst_n_apb, i_clk_mclk, i_rst_n_mclk;
  logic i_apb_psel, i_apb_penable, i_apb_pwrite;
  logic [15:0] i_apb_paddr;
  logic [31:0] i_apb_pwdata;
  logic [3:0] i_apb_pstrb;
  logic [2:0] i_apb_pprot;
  logic o_apb_pready, o_apb_pslverr;
  logic [31:0] o_apb_prdata;
  logic i_protect_en, i_slverr_en;
  logic o_bclk_tx, o_bclk_tx_oe, i_bclk_tx, o_ws_tx, o_ws_tx_oe, i_ws_tx;
  logic [3:0] o_sdo;
  logic o_sdo_oe;
  logic o_bclk_rx, o_bclk_rx_oe, i_bclk_rx, o_ws_rx, o_ws_rx_oe, i_ws_rx;
  logic [3:0] i_sdi;
  logic o_int_i2s, o_int_i2s_tx, o_int_i2s_rx;
  function new(int tx_en_, int rx_en_, int tx_lines_, int rx_lines_, int depth_, int max_slots_, int fmt_ext_en_, int pack_en_, int master_en_, int ondem_en_, int tri_en_, int hung_en_, int dma_en_, int line_en_, int aud_en_, int lpbk_en_, int sync_depth_);
    TX_EN = tx_en_;    RX_EN = rx_en_;    TX_LINES = tx_lines_;    RX_LINES = rx_lines_;    DEPTH = depth_;    MAX_SLOTS = max_slots_;    FMT_EXT_EN = fmt_ext_en_;    PACK_EN = pack_en_;    MASTER_EN = master_en_;    ONDEM_EN = ondem_en_;    TRI_EN = tri_en_;    HUNG_EN = hung_en_;    DMA_EN = dma_en_;    LINE_EN = line_en_;    AUD_EN = aud_en_;    LPBK_EN = lpbk_en_;    SYNC_DEPTH = sync_depth_;
    SD = SYNC_DEPTH;
    WE = SD;
    WLA = SD + 5;
    WLM = SD + 4;
    EVE = 2;
    EVL = 8;
    MSL = 4;
    LDA = 2 * SD + 6;
    LDM = 4 * SD + 10;
    MKA = 2 * SD + 8;
    MKM = 2 * SD + 8;
    Z0A = 4;
    Z1M = SD + 14;
    Z2A = SD + 16;
    init_names(); init_state();
    pub_lo[0] = 0; pub_hi[0] = 0; pub_lo[1] = 0; pub_hi[1] = 0;
    wst[0] = 0; wst[1] = 0; h_act[0] = 0; h_act[1] = 0;
    gs[0] = -1; gs[1] = -1; fs_t[0] = 0; fs_t[1] = 0; off_t[0] = 0; off_t[1] = 0; st0arm[0] = 0; st0arm[1] = 0; firstsl = 0;
    gz = 0;
    sh_en_q = 0;
    errs = 0;
  endfunction

  // ---------------------------------------------------------------- windows (derivation in NOTES.md)
  int SD  ;
  int WE  ;        // word count crossing, earliest: destination edges after the move
  int WLA ;    // to the APB side, latest
  int WLM ;    // to the master clock side, latest
  int EVE ;         // event crossing, earliest APB edges
  int EVL ;         // event crossing, latest APB edges
  int MSL ;         // master clock cycles between a pin event and the action inside the IP, latest
  int LDA ;   // snapshot handshake, latest: APB part
  int LDM ;  // snapshot handshake, latest: master clock part
  int MKA ;   // mask handshake, latest: APB part
  int MKM ;   // mask handshake, latest: master clock part
  int Z0A ;            // flush request: APB part
  int Z1M ;      // flush in the master clock domain
  int Z2A ;      // flush done back in the APB domain
  localparam int HMAX = 40;           // largest number of hypotheses

  // ---------------------------------------------------------------- checks
  localparam int NCHK = 18;
  string nm[1:NCHK];
  int n_ok[1:NCHK], n_bad[1:NCHK], n_open[1:NCHK];
  int cnt_ql, cnt_lost, cnt_br;     // fallbacks: content not known, position not known, branches
  function void init_names();
    nm[1]  = "RM-01 APB response time: one wait state, none for a rejected access [REQ-IF-001, REQ-IF-002, 11.4]";
    nm[2]  = "RM-02 PSLVERR [REQ-IF-003, REQ-IF-004, 11.4]";
    nm[3]  = "RM-03 read data of constants, control registers, reserved, write-only and unmapped [REQ-IF-004, REQ-IF-005, REQ-REG-005, REQ-REG-008]";
    nm[4]  = "RM-04 no cause or flag without a possible event [REQ-IF-010, 6.4]";
    nm[5]  = "RM-05 the cause or flag of an event is set and kept [REQ-IF-010, 6.4]";
    nm[6]  = "RM-06 busy and interrupt pending flags [REQ-FUNC-026, ASM-019, 11.3]";
    nm[7]  = "RM-07 level, empty and full [REQ-FUNC-013, 7.2, 10.4]";
    nm[8]  = "RM-08 received words in the data register [REQ-FUNC-003, 009 to 012, 030, 035, 036, 039]";
    nm[9]  = "RM-09 transmitted bits on the pins [REQ-FUNC-003, 009 to 012, 014, 032, 034, 035, 038]";
    nm[10] = "RM-10 o_int_i2s [REQ-IF-010, REQ-IF-013, WF-015]";
    nm[11] = "RM-11 o_int_i2s_tx [REQ-IF-013]";
    nm[12] = "RM-12 o_int_i2s_rx [REQ-IF-013]";
    nm[13] = "RM-13 output enables [REQ-FUNC-020, REQ-FUNC-033, REQ-FUNC-039]";
    nm[14] = "RM-14 outputs of a stopped, slave or absent unit are low [REQ-FUNC-001, REQ-FUNC-020, DEC-019]";
    nm[15] = "RM-15 master bit clock half period and launch edge [REQ-FUNC-017, REQ-IF-011]";
    nm[16] = "RM-16 master frame sync shape [REQ-FUNC-004 to 008]";
    nm[17] = "RM-17 start, stop and spacing of master frames [REQ-FUNC-002, 014, 015, 021, 027, 032]";
    nm[18] = "RM-18 group start in one master clock cycle [REQ-FUNC-040]";
    foreach (n_ok[i]) begin n_ok[i] = 0; n_bad[i] = 0; n_open[i] = 0; end
    cnt_ql = 0; cnt_lost = 0; cnt_br = 0;
  endfunction
  function int total_bad();
    int s; s = 0;
    foreach (n_bad[i]) s += n_bad[i];
    return s;
  endfunction
  function void bad(int i, string info);
    n_bad[i]++;
    if (n_bad[i] <= 5) $display("MODEL FAIL @%0t: %s %s%s", $time, nm[i], info, tag);
  endfunction
  string tag = "";     // text of the bench at the end of a failure line
  function void judge(int i, bit good, string info);
    if (good) n_ok[i]++; else bad(i, info);
  endfunction

  // ---------------------------------------------------------------- state
  int ac, mc;                        // clock edges processed so far in each domain
  logic [31:0] sh[256], shu[256];    // register shadows and their unknown bits
  int arel, mrel;                    // edges since the reset pins were released
  bit broken;                        // one domain was reset alone: levels not judged until the global soft reset
  // causes 0..8 = i2s_irq_raw, 9 tx sync flag, 10 tx hung flag, 11 rx sync flag, 12 rx hung flag
  localparam int NB = 13;
  logic [NB-1:0] r_lo, r_hi, p_lo, p_hi, p_clr, p_may, p_must;
  evt_t evq[NB][$];
  logic [8:0] p_en, inj_d;
  int last_ac[2][NB], last_mc[2][NB];
  int sel_ac;
  bit pin_v;
  // APB transfer
  bit fired, rd_v, rd_open;
  bit err_prev, err_open;
  logic [15:0] rd_a;
  logic [31:0] rd_lo, rd_hi;
  int  rd_kind;                      // 0 plain, 1 raw, 2 masked, 3 unit status, 4 global status, 5 receive data
  logic [NB-1:0] rd_en;
  bit  push_v; logic [31:0] push_d, push_u; bit push_m;
  // units
  typedef enum int {F_OFF, F_WAIT, F_ARM, F_RUN, F_WFALL, F_LOST} fst_t;
  fst_t st[2];
  cfg_t cfg[2];
  Hyp hy[2][$];
  bit  ql[2]; int qlo[2], qhi[2];
  int  load_e[2], load_l[2], load_s[2];
  bit  stop_p[2], rst_p[2]; int stop_e[2], stop_l[2], stop_s[2];
  int  bo_e[2], bo_l[2], bo_s[2];
  bit  z[2], dirty[2], dp[2]; int zmc0[2], zac0[2], zst[2], zcnt[2], zhi[2]; bit zfl[2];
  int  may_ac[2];                    // until this APB edge every serial event of the unit is possible
  ent_t mk[2][$]; int mkb[2];
  ent_t mu[$];
  // follower
  int  bi[2], sl[2], sb[2];          // bit in the frame, slot, bit in the slot
  bit  zsl[2];                       // the running slot was touched by a flush or soft reset, or its word is not known
  int  la_c[2];                      // time of the last edge to the active level of the frame sync
  bit  fend, fmix;                   // stop at the end of a frame; in this frame it was open whether the unit takes part
  bit  mixd[2];                      // content fallback began while it was open whether the unit takes part
  bit  ina[2];                       // the frame sync was inactive since the last sample edge or since the load
  bit  ns[2], late[2], xpn[2], wls[2], aed[2], wap[2], tol[2], fin[2];
  int  tp1[2], tp2[2], tk_c[2], sm_c[2], ed_c[2], tr_c[2], tra[2];
  int  te1[2], te2[2];               // APB time at the last two launch edges
  bit  pre[2]; int pre_e[2];         // a slot of words possibly moved before the slot is confirmed
  int  start_c[2];
  bit  fm0, fm1;                     // the transmit frame may be unmuted / muted
  bit  nodata, lbhid;
  logic [31:0] ob[4]; logic [31:0] oo; bit idle_ok;
  logic [31:0] rb[4], rbu[4];
  // hung timer and silence
  int  hb_e[2], hb_l[2]; bit hcr[2], hdn[2];
  int  clo, chi; bit fired_s, firedm, fnz, funk, fany;
  // pin history: index 0 is the newest sample
  localparam int HL = 8;
  logic [HL-1:0] h_act[2];            // the unit was active
  logic [HL-1:0] h_ob[2], h_ow[2], h_oboe[2], h_owoe[2], h_ib[2], h_iw[2], h_soe;
  logic [3:0] h_sdo[HL], h_sdi[HL];
  int off_c[2], hcnt;
  logic [1:0] lbs[2], lbn[2];        // bit clock level of the stopped unit {may be high, may be low}: now, and after the loaded configuration
  // global soft reset with the unit enabled
  bit opn[2];                        // enabled on the clock of a unit that was off and no master
  bit rs2[2];                        // a second flush or reset was written before the first one was done
  bit rs[2];                         // slave on the clock of the other unit: the old clock of the clock master is still seen
  int rchg[2], rlau[2], rpos[2], rlim[2];   // master in loopback: last bit clock edge, last launch edge, bit position (-9: not known), time since the reset must be done

  function int lines(int u); return u == 0 ? TX_LINES : RX_LINES; endfunction
  function bit built(int u); return u == 0 ? TX_EN != 0 : RX_EN != 0; endfunction
  function bit both(); return TX_EN != 0 && RX_EN != 0; endfunction
  function int ix(logic [15:0] a); return int'(a[9:2]); endfunction
  function int bs(int u, int o); return (u == 0 ? 64 : 128) + o; endfunction   // word index of a unit register
  localparam int R_CTRL = 0, R_FRAME = 1, R_SYNC = 2, R_CLK = 3, R_MASK = 4, R_FIFO = 5, R_STS = 6, R_TMO = 8, R_LINE = 9,
                 R_SIL = 10;
  localparam int CFG_IRQ_EN = 5, CFG_IRQ_INJ = 6;
  function logic [3:0] lmask(int u);
    logic [3:0] b; b = 4'((1 << lines(u)) - 1);
    return LINE_EN != 0 ? sh[bs(u, R_LINE)][3:0] & b : b;
  endfunction
  function int cap(int u); return built(u) ? DEPTH * $countones(lmask(u)) : 0; endfunction
  function int wm(int u); return int'(sh[bs(u, R_FIFO)][11:0]); endfunction
  function bit en(int u); return sh[bs(u, R_CTRL)][0]; endfunction

  function bit curact(int u);      // frame sync of the pins of a slave is active now
    int o, d; bit run;
    if (!srcm(u)) return h_iw[cfg[u].sh ? 1 - u : u][SD] == cfg[u].alv;
    o = 1 - u; d = SD;       // shared clock: the level counts only while the clock master is active (10.1 ARM, ASM-023)
    run = cfg[u].lpbk ? h_act[o][o == 0 ? SD - 1 : 0] : h_oboe[o][d];
    return run && h_ow[o][d] == cfg[u].alv;
  endfunction
  // configuration snapshot from the registers
  function cfg_t snap(int u);
    cfg_t c; logic [31:0] k, f, s; int fmt;
    k = sh[bs(u, R_CTRL)]; f = sh[bs(u, R_FRAME)]; s = sh[bs(u, R_SYNC)];
    c.ms = k[4] && MASTER_EN != 0;
    c.sh = k[5] && both() && !(u == 0 && sh[bs(1, R_CTRL)][5]);
    if (c.sh) c.ms = 0;
    c.ondem = k[6] && ONDEM_EN != 0 && c.ms;
    c.aut = k[7];
    c.tri_ = k[8] && TRI_EN != 0 && u == 0;
    c.mono = k[10] && AUD_EN != 0;
    c.sext = k[11] && AUD_EN != 0 && u == 1;
    c.padz = k[12] && c.tri_;
    c.grp = k[13] && both();
    c.lpbk = sh[2][8] && LPBK_EN != 0 && both();
    fmt = FMT_EXT_EN != 0 ? int'(f[2:0]) : 1;
    if (fmt > 5) fmt = 1;
    c.align = f[3];
    c.pack = f[4] && PACK_EN != 0 && !c.mono;
    c.nslot = int'(f[13:8]); c.slotw = int'(f[21:16]); c.dataw = int'(f[29:24]);
    c.n = c.nslot * c.slotw;
    c.early = fmt == 1 || fmt == 3 || fmt == 5 || (fmt == 0 && s[9]);
    c.alv = !(fmt == 1 || fmt == 2 || (fmt == 0 && s[8]));
    case (fmt)
      0: c.syncw = int'(s[5:0]);
      1, 2: c.syncw = (c.nslot % 2 == 0) ? c.n / 2 : -1;
      3, 5: c.syncw = 1;
      default: c.syncw = c.slotw;
    endcase
    c.bpol = s[12];
    c.div = int'(sh[bs(u, R_CLK)][15:0]);
    c.lm = lmask(u); c.nl = $countones(c.lm);
    c.tmo = HUNG_EN != 0 ? int'(sh[bs(u, R_TMO)][15:0]) : 0;
    c.nfrm = (u == 1 && AUD_EN != 0) ? int'(sh[bs(u, R_SIL)][15:0]) : 0;
    c.crn = c.div == 1 && c.bpol && !c.alv;
    c.ok = c.nslot >= 1 && c.nslot <= MAX_SLOTS && (FMT_EXT_EN != 0 || c.nslot == 2) && c.slotw >= 8 && c.slotw <= 32 &&
           c.dataw >= 8 && c.dataw <= c.slotw && (!c.pack || c.dataw <= 16) && (!c.ms || c.div >= 1) &&
           (fmt != 0 || (c.syncw >= 1 && c.syncw <= c.slotw)) && (c.syncw < c.n) && c.nl > 0;
    for (int i = 0; i < 11; i++) if (i != R_STS && i != 7 && i != R_FIFO && i != R_MASK && shu[bs(u, i)] != 0) c.ok = 0;
    return c;
  endfunction

  // ---------------------------------------------------------------- hypotheses
  function void goql(int u);
    int h;
    if (ql[u]) return;
    h = lhi(u); rel_first(u); mixd[u] = n_on(u) != hy[u].size();
    last_ac[u][0] = ac; last_mc[u][0] = mc; ql[u] = 1; cnt_ql++; hy[u].delete(); qlo[u] = 0; qhi[u] = u == 0 ? h : cap(u); pre[u] = 0;
  endfunction
  function void golost(int u);
    if (st[u] != F_LOST) cnt_lost++;
    goql(u); rel_all(u); st[u] = F_LOST; stop_p[u] = 0; rs[u] = 0; bo_e[u] = ac + 1; bo_l[u] = INF; bo_s[u] = -1; hcr[u] = 0;
  endfunction
  function void single(int u, bit on);
    Hyp h; h = new(); h.on = on; h.mi = mkb[u]; h.mask = mk[u][mk[u].size()-1].d;
    hy[u].delete(); hy[u].push_back(h); ql[u] = 0; pre[u] = 0;
  endfunction
  function void merge(int u);
    int i, j;
    if (hy[u].size() < 2) return;
    i = 0;
    while (i < hy[u].size()) begin
      j = i + 1;
      while (j < hy[u].size()) begin
        if (hy[u][i].same(hy[u][j])) begin
          if (hy[u][j].mi < hy[u][i].mi) hy[u][i].mi = hy[u][j].mi;
          hy[u].delete(j);
        end else j++;
      end
      i++;
    end
    if (hy[u].size() > HMAX) goql(u);
  endfunction
  // running unit, FIFO known to be empty: what the frame engine does is open
  function void qexit(int u);
    Hyp h;
    // in a frame the half of a packed word, the mono word and a changed mask are not known: wait for the end of the frame
    if (st[u] == F_RUN && (cfg[u].pack || cfg[u].mono || mk[u].size() > 1)) begin goql(u); return; end
    // the word of the next slot can have left the FIFO already
    if (u == 0 && st[0] == F_RUN && (bi[0] < 0 || sb[0] == cfg[0].slotw - 1)) begin goql(0); return; end
    if (u == 0 && st[0] == F_RUN) zsl[0] = 1;               // the word of the running slot is not known
    hy[u].delete(); ql[u] = 0; pre[u] = 0;
    for (int c = 0; c < 4; c++) begin
      h = new(); h.on = 1; h.fr = (st[u] == F_RUN); h.take = c[0]; h.mi = mkb[u]; h.mask = mk[u][mk[u].size()-1].d;
      if (cfg[u].aut) h.skip = c[1]; else h.err = c[1];
      h.errt = mc; h.got = 1; h.own = 2;
      hy[u].push_back(h);
    end
  endfunction
  // level range on the APB side, value held before the next APB edge
  function int hlo(int u, Hyp h);
    int v;
    v = (u == 0) ? h.w.size() + h.pl(ac) : h.wl(ac);
    if (u == 0 && pre[0] && ac >= pre_e[0]) v -= cfg[0].nl;
    if (z[u] || dirty[u]) v = 0;
    return v < 0 ? 0 : v;
  endfunction
  function int hhi(int u, Hyp h);
    int v;
    v = (u == 0) ? h.w.size() + h.pe(ac) : h.we(ac);
    if (u == 1 && pre[1] && ac >= pre_e[1]) v += cfg[1].nl;
    if ((z[u] || dirty[u]) && zhi[u] > v) v = zhi[u];
    return v > cap(u) ? cap(u) : v;
  endfunction
  function int llo(int u);
    int v, x;
    if (ql[u] || hy[u].size() == 0) return qlo[u];
    v = INF;
    foreach (hy[u][i]) begin x = hlo(u, hy[u][i]); if (x < v) v = x; end
    return v;
  endfunction
  function int lhi(int u);
    int v, x;
    if (ql[u] || hy[u].size() == 0) return qhi[u] > cap(u) ? cap(u) : qhi[u];
    v = 0;
    foreach (hy[u][i]) begin x = hhi(u, hy[u][i]); if (x > v) v = x; end
    return v;
  endfunction
  function int n_on(int u);
    int n; n = 0;
    foreach (hy[u][i]) if (hy[u][i].on) n++;
    return n;
  endfunction
  function bit unsure(int u); return ql[u] || dirty[u] || z[u]; endfunction

  // ---------------------------------------------------------------- events from the master clock domain
  // s: master clock cycles until the latest time starts; -1: hold until rel_ev
  function void ev(int u, int b, bit must, int s, int e = -1);
    evt_t x;
    x.e = (e >= 0 ? e : back(u)) + EVE;
    x.l = INF; x.s = s; x.must = must; x.taint = 0; x.solo = 0; x.id = u;
    if (clr_ac[b] >= x.e) x.must = 0;         // set and already cleared by software
    // the same after a clear since the first possible time of this event (ev_first, U19)
    if (b == 1 || b == 4) foreach (evq[b][i]) if (evq[b][i].id == u && !evq[b][i].must && evq[b][i].taint) x.must = 0;
    if (unsure(u) && b != 7) x.must = 0;
    if (z[u] || st[u] == F_LOST) x.must = 0;
    if (ac - last_ac[u][b] < 10 || mc - last_mc[u][b] < 10) x.must = 0;     // merged events (ASM-017)
    last_ac[u][b] = ac; last_mc[u][b] = mc;
    evq[b].push_back(x);
    if (dbg) $display("E%0d ev unit=%0d cause=%0d must=%b e=%0d s=%0d ac=%0d mc=%0d", $time, u, b, x.must, x.e, s, ac, mc);
  endfunction
  int clr_ac[NB];   // APB time of the last clear of each cause
  int ac_h[8];      // APB time at the last master clock edges
  bit dbg = 0;      // trace of the events, for the work on the bench only
  // Possible underrun or overrun of the slot or frame that begins next. A word may leave the FIFO up to one bit before its slot
  // (U19), and without early frame sync the start is confirmed only at the sample edge, so the cause can come before the decision.
  function void ev_first(int u);
    evt_t x; int a, n, b; bit k;
    // a slave receiver decides at the first sample edge, which the model sees before the IP: nothing can come earlier
    if (cfg[u].ondem || u == 1 && (!cfg[1].aut || !cfg[1].ms) || ql[u] || dirty[u]) return;
    if (!(st[u] == F_ARM && !cfg[u].early || st[u] == F_RUN && (bi[u] < 0 || bi[u] == cfg[u].n - 1 || u == 0 && sb[0] == cfg[0].slotw - 1))) return;
    b = u == 0 ? 1 : 4; k = 0;
    foreach (evq[b][i]) if (evq[b][i].s == -1 && evq[b][i].id == u) return;
    foreach (hy[u][i]) if (!hy[u][i].err && !hy[u][i].skip) foreach (mk[u][j]) if (j >= hy[u][i].mi - mkb[u]) begin
      n = cfg[u].aut ? wpl(u, mk[u][j].d, 1) : 1;
      a = u == 0 ? hy[0][i].wl(tp1[0] - 3) / cfg[0].nl : DEPTH - occr(hy[1][i].w.size() + hy[1][i].pe(tp1[1] - 3 - SD)) / cfg[1].nl;
      if (a < n) k = 1;
    end
    if (!k) return;
    x.e = back(u) + EVE; x.l = INF; x.s = -1; x.must = 0; x.taint = 0; x.solo = 0; x.id = u;
    evq[b].push_back(x);
  endfunction
  // an APB clock faster than the master clock can show the cause before the model has seen the launch edge
  function bit fast(); return ac_h[0] - ac_h[2] > 2; endfunction
  function void rel_first(int u); rel_ev(u, u == 0 ? 1 : 4, 0, MSL + SD); endfunction
  // The pins of a master receiver are followed with the delay of its data, SD master clock cycles.
  function int back(int u); return u == 1 && cfg[1].ms ? ac_h[SD] : ac; endfunction
  // With a fast APB clock the causes of its frame end can come before the follower is there.
  function bit rx_ahead();
    int n; n = 0;
    if (!cfg[1].ms || st[1] != F_RUN && st[1] != F_ARM || ac_h[0] - ac_h[SD] < 1) return 0;
    for (int i = 0; i < SD; i++) if (h_ob[1][i] != h_ob[1][i+1] && h_ob[1][i] == cfg[1].bpol) n++;
    if (st[1] == F_ARM) return n > 0;
    if (bi[1] >= 0 && sb[1] <= wpos() && (sb[1] + n > wpos() || sb[1] + n == wpos() && h_ob[1][0] != cfg[1].bpol)) return 1;   // end of a word
    return bi[1] + n >= cfg[1].n || bi[1] + n == cfg[1].n - 1 && h_ob[1][0] != cfg[1].bpol;
  endfunction
  function void rel_ev(int u, int b, bit keep, int s);
    foreach (evq[b][i]) if (evq[b][i].s == -1 && evq[b][i].id == u) begin
      evq[b][i].s = s;
      if (!keep) evq[b][i].must = 0;
    end
  endfunction
  function void rel_all(int u);
    for (int b = 0; b < NB; b++) rel_ev(u, b, 0, MSL + SD);
  endfunction
  function void rel_sync(int u, bit keep);
    rel_ev(u, 5, keep, MSL + SD); rel_ev(u, u == 0 ? 9 : 11, keep, MSL + SD);
  endfunction
  function void ev_sync(int u, bit must, int s);
    ev(u, 5, must, s); ev(u, u == 0 ? 9 : 11, must, s);
  endfunction
  function void ev_hung(int u, bit must, int s);
    ev(u, 6, must, s); ev(u, u == 0 ? 10 : 12, must, s);
  endfunction
  // an event of the APB domain: visible after the edges e to l from now
  function void ev_apb(int b, bit must, int e, int l);
    evt_t x;
    x.e = ac + e; x.l = ac + l; x.s = 0; x.must = must; x.taint = 0; x.solo = 0; x.id = 2;
    evq[b].push_back(x);
  endfunction

  // ---------------------------------------------------------------- start, stop, flush
  function void do_load(int u);
    cfg_t c; int o;
    c = snap(u); o = 1 - u;
    rst_p[u] = 0; stop_p[u] = 0; stop_l[u] = INF; stop_s[u] = -1; zsl[u] = 0; rs[u] = 0;
    cfg[u] = c; bo_e[u] = INF; bo_l[u] = INF; bo_s[u] = -1;
    late[u] = 0; xpn[u] = 0; ns[u] = 0; pre[u] = 0; if (!z[u]) dirty[u] = 0; hcr[u] = 0; hdn[u] = 0; tol[u] = 0; fin[u] = 0;
    clo = u == 1 ? 0 : clo; chi = u == 1 ? 0 : chi;
    if (u == 1) begin fired_s = 0; firedm = 0; end
    if (u == 0) begin nodata = c.sh && int'(sh[bs(1, R_CLK)][15:0]) < SD + 2 && sh[bs(1, R_CTRL)][4]; lbhid = 0; end
    gs[u] = -1; mixd[u] = 0; aed[u] = 0; la_c[u] = 0; ina[u] = 0; wls[u] = c.ms ? 0 : curact(u);
    lbn[u] = lbm(c);
    if (!c.ok || broken) begin golost(u); return; end
    foreach (hy[u][i]) begin hy[u][i].on = 0; hy[u][i].fr = 0; hy[u][i].err = 0; hy[u][i].skip = 0; end
    st[u] = c.ms ? F_WAIT : F_ARM;
    load_e[u] = mc + 2; load_l[u] = INF; load_s[u] = LDA;
    tp1[u] = mc; tp2[u] = mc; te1[u] = ac; te2[u] = ac;
    hb_e[u] = mc; hb_l[u] = mc;
    if (c.grp) begin
      if (st[o] != F_OFF && st[o] != F_LOST && cfg[o].grp && en(o) && !stop_p[o]) begin
        if (load_e[o] == INF) begin load_e[o] = mc + 2; load_s[o] = LDA; end
        else load_s[u] = -1;       // the other unit runs already: not described, the start stays open
      end else if (st[o] == F_LOST && en(o)) begin load_e[u] = mc + 2; load_s[u] = -1; end    // state of the partner not known
      else begin load_e[u] = INF; load_s[u] = -1; end
    end
    // a unit on the clock pins of a slave unit: not stated whether it waits for that unit (U), open until both are loaded
    // or until the other unit is loaded as clock master (REQ-FUNC-019)
    opn[u] = c.sh && !srcm(u) && st[o] == F_OFF;
    if (both() && !c.sh && !c.ms && st[o] == F_ARM && cfg[o].sh && n_on(o) == 0) begin load_l[o] = INF; load_s[o] = LDA; end
  endfunction
  function logic [1:0] lbm(cfg_t c); return c.ms && c.bpol ? 2'b10 : 2'b01; endfunction   // {may be high, may be low}
  function void eng_off(int u);
    bit wa;                          // the unit was waiting for its start
    bit sw, si;
    bit ar;                          // a slave that was waiting for a frame sync
    bit am;                          // started again before the stop was certain, and a frame sync was seen since then
    am = rst_p[u] && (st[u] == F_ARM || n_on(u) != hy[u].size() || ql[u]) && !cfg[u].ms && (fs_t[u] > wst[u] || ed_c[u] > wst[u] || aed[u]);
    // the unit was still waiting for its first frame, or may have been: an edge just before the stop can have started a frame
    if (!cfg[u].ms && st[u] != F_LOST && !rst_p[u] && la_c[u] >= tp2[u] - 2 && la_c[u] > 0 && (fend ? fmix : ql[u] ? mixd[u] : n_on(u) != hy[u].size())) begin golost(u); return; end
    if (!cfg[u].ms && st[u] != F_LOST && rst_p[u] && la_c[u] >= tp2[u] - 2 && la_c[u] > 0 && fend && fmix) begin golost(u); return; end
    // stopped before it was certain that the configuration was loaded: the level before it stays possible
    if (st[u] == F_RUN || cfg[u].ms && st[u] != F_WAIT || load_l[u] != INF && load_l[u] < stop_e[u]) lbs[u] = lbn[u]; else lbs[u] |= lbn[u];
    wa = st[u] == F_WAIT; ar = (st[u] == F_ARM || n_on(u) != hy[u].size() || ql[u]) && !cfg[u].ms;
    // a slave whose expected frame sync did not come: the sync error can come together with the stop (U25)
    if (!cfg[u].ms && (late[u] || xpn[u]) && st[u] != F_LOST) ev_sync(u, 0, MSL + SD);
    st[u] = F_OFF; off_c[u] = mc; pre[u] = 0; ns[u] = 0; late[u] = 0; xpn[u] = 0; hcr[u] = 0; stop_p[u] = 0;
    if (bo_e[u] == INF) bo_e[u] = back(u) + 1;
    bo_l[u] = INF; bo_s[u] = MSL;
    if (!z[u]) dirty[u] = 0;         // words stored during a pending flush stay possible
    rel_all(u);
    if (both() && cfg[1-u].sh && !srcm(1-u) && !stop_p[1-u] && (st[1-u] == F_ARM || st[1-u] == F_RUN)) golost(1-u);
    foreach (hy[u][i]) begin hy[u][i].on = 0; hy[u][i].fr = 0; hy[u][i].half = 0; end
    merge(u);
    if (rst_p[u]) begin rst_p[u] = 0; if (en(u)) begin
      sw = wls[u]; si = ina[u]; do_load(u);
      if (ar && st[u] == F_ARM) begin wls[u] = sw; ina[u] = si; end      // an edge that is still on its way through the synchronizer counts
      if ((am || cfg[u].lpbk && cfg[u].ms) && st[u] != F_LOST) golost(u);   // in loopback a short stop is not seen on the pins
      // the stop is known late: the second load can have come at any time after the second enable
      if ((ar && st[u] == F_ARM || (wa || cfg[u].lpbk) && st[u] == F_WAIT) && load_e[u] != INF && load_e[u] > wst[u] + 2) load_e[u] = wst[u] + 2;
    end end
  endfunction
  int wst[2];                        // time of the last start by software
  function void w_start(int u);
    wst[u] = mc;
    if (st[u] == F_LOST && both() && st[1-u] == F_WAIT && cfg[1-u].grp && load_e[1-u] == INF) begin load_e[1-u] = mc + 2; load_l[1-u] = INF; load_s[1-u] = -1; end
    if (st[u] == F_LOST) lbn[u] |= lbm(snap(u));
    if (st[u] == F_OFF) do_load(u);
    else begin rst_p[u] = 1; if (st[u] == F_RUN && !cfg[u].ms && anyerr(u)) golost(u); end
  endfunction
  function void w_stop(int u);
    rst_p[u] = 0;
    grp_open(u);
    if (st[u] == F_OFF || st[u] == F_LOST) return;
    if (st[u] == F_WAIT || n_on(u) != hy[u].size() && !ql[u]) bo_e[u] = ac;
    if (st[u] == F_RUN && !cfg[u].ms && anyerr(u)) bo_e[u] = ac;
    if (!stop_p[u]) begin stop_p[u] = 1; stop_e[u] = mc + 1; stop_l[u] = INF; stop_s[u] = 2; end
  endfunction
  // the partner of a group start is stopped or reset: whether the waiting unit has already got its start is not known
  function void grp_open(int u);
    int o; o = 1 - u;
    if (both() && cfg[u].grp && cfg[o].grp && st[o] == F_WAIT && load_e[o] != INF) begin load_l[o] = INF; load_s[o] = -1; end
  endfunction
  // kind 0: flush, 1: soft reset
  // both_: the global soft reset, both units are reset by the same write
  function void w_zone(int u, bit srst, bit both_ = 0);
    bit alle, o_z; cfg_t c; int o;
    o = 1 - u; o_z = z[u];
    if (!built(u)) return;
    if (srst) grp_open(u);
    if (u == 1 && !o_z) zpop = 0;
    if (z[u]) begin
      foreach (hy[u][i]) if (hy[u][i].w.size() > 0) begin zst[u] = 0; zcnt[u] = Z0A; end
    end
    zhi[u] = z[u] ? (lhi(u) > zhi[u] ? lhi(u) : zhi[u]) : lhi(u);
    if (u == 1) begin                // words on their way, and words stored before the flush reaches the FIFO
      foreach (hy[1][i]) if (hy[1][i].w.size() > zhi[1]) zhi[1] = hy[1][i].w.size();
      if (pre[1] || srst && (st[1] == F_RUN || st[1] == F_LOST)) zhi[1] += 2 * $countones(lmask(1));
      if (zhi[1] > cap(1)) zhi[1] = cap(1);
    end
    alle = !ql[u] && hy[u].size() > 0;
    foreach (hy[u][i]) if (!hy[u][i].err || !hy[u][i].on) alle = 0;
    z[u] = 1; zst[u] = 0; zcnt[u] = Z0A; zmc0[u] = mc; zac0[u] = ac;
    // U14: a second flush or reset before the first one is done: the unit can be reset once more, so it can start later than the other one
    if (o_z && zfl[u] && !both_) begin
      rs2[u] = 1;
      if (cfg[u].sh && !cfg[u].ms && st[u] == F_ARM && !rs[u]) begin load_l[u] = INF; load_s[u] = LDA; end
      if (both() && cfg[u].ms && cfg[1-u].sh && (st[1-u] == F_ARM || st[1-u] == F_RUN)) golost(1 - u);
    end else rs2[u] = 0;
    zfl[u] = srst || zfl[u] && o_z;          // a flush after a soft reset that is not complete does not take it back
    push_v = (u == 0) ? 0 : push_v;
    if (srst) begin
      dirty[u] = 0; c = snap(u);
      lbs[u] |= 2'b01 | (st[u] != F_OFF ? lbn[u] : 2'b00);      // level after a soft reset: not stated (U44)
      if (st[u] != F_OFF && en(u)) lbn[u] = st[u] == F_LOST ? lbn[u] | lbm(c) : lbm(c);
      for (int b = 0; b < NB; b++)       // the flags are reset; whether the raw causes are is not clear (U)
        if ((u == 0 && (b == 1 || b == 2 || b == 9 || b == 10)) || (u == 1 && (b == 4 || b == 8 || b == 11 || b == 12)) ||
            b == 5 || b == 6 || b == 7) r_lo[b] = 0;
      if (st[u] == F_OFF) single(u, 0);
      else if (!en(u)) begin
        single(u, 0); st[u] = F_OFF; off_c[u] = mc; bo_e[u] = ac + 1; bo_l[u] = INF; bo_s[u] = -1; stop_p[u] = 0; rst_p[u] = 0;
      end else if (!c.ok || broken || (c != cfg[u] && st[u] != F_LOST) || (c.ms && c.lpbk && !both_) || (c.ms && st[u] == F_WAIT)) golost(u);
      else begin
        rchg[u] = st[u] == F_RUN || st[u] == F_ARM ? tr_c[u] : mc; rlau[u] = tk_c[u]; rpos[u] = st[u] == F_RUN ? bi[u] : -9; rlim[u] = 0;
        single(u, 0); cfg[u] = c; stop_p[u] = 0; rst_p[u] = 0; stop_l[u] = INF; stop_s[u] = -1;
        bo_e[u] = INF; bo_l[u] = INF; bo_s[u] = -1; late[u] = 0; xpn[u] = 0; ns[u] = 0; hcr[u] = 0; hdn[u] = 0;
        load_e[u] = mc + 1; load_l[u] = INF; load_s[u] = c.grp ? -1 : LDA; aed[u] = 0; ina[u] = 0; wls[u] = c.ms ? 0 : curact(u); hb_e[u] = mc; hb_l[u] = mc; if (u == 1) begin clo = 0; chi = 0; firedm = 1; fired_s = 0; end
        st[u] = c.ms ? F_WFALL : F_ARM; rs[u] = both_ && srcm(u);
      end
      if (!both_ && both() && cfg[o].sh && (st[o] == F_RUN || st[o] == F_ARM)) golost(o);   // its clock is cut at any place
      if (both() && cfg[o].sh) may_ac[o] = INF;   // ASM-028: the other unit sees a cut frame
    end else begin
      if (st[u] == F_OFF || n_on(u) == 0 && !ql[u] && (st[u] == F_ARM || st[u] == F_WAIT)) single(u, 0);
      else if (alle && (!cfg[u].ms || st[u] == F_ARM)) begin
        if (cfg[u].ms) single(u, 1);
        else begin
          single(u, 0); st[u] = F_ARM; late[u] = 0; xpn[u] = 0; load_e[u] = mc + 1; load_l[u] = INF; load_s[u] = Z0A;
        end
      end else if (!ql[u] && n_on(u) != hy[u].size()) golost(u);     // not known whether the unit takes part in the frame
      else begin
        single(u, 1); dirty[u] = 1; dp[u] = 0; rel_ev(u, 7, 1, MSL);
        rel_ev(u, 5, 0, MSL);
      end
    end
  endfunction
  function void zone_end(int u);
    z[u] = 0; zhi[u] = 0;
    may_ac[u] = ac + EVL + 2;
    if (may_ac[1-u] == INF) may_ac[1-u] = ac + 40;
    foreach (hy[u][i]) hy[u][i].zacc = 0;
    if (zfl[u] && !broken) begin r_lo[u == 0 ? 9 : 11] = 0; end
    if (st[u] == F_OFF && bo_l[u] == INF && bo_s[u] < 0) bo_l[u] = ac;
    if (st[u] == F_WFALL) golost(u);
    if (dirty[u]) begin
      dirty[u] = 0;
      if (u == 1 || dp[u]) begin goql(u); qhi[u] = cap(u); end
      else if (st[u] == F_LOST) begin goql(u); qhi[u] = 0; end
      else qexit(u);
    end
    if (u == 1 && zpop && !ql[1] && !dirty[1]) goql(1);
    if (u == 1) zpop = 0;
    if (ql[u] && st[u] == F_OFF) begin qlo[u] = 0; end
    if (load_s[u] > 0) load_s[u] = LDA;
    merge(u);
  endfunction

  // ---------------------------------------------------------------- transmit push
  function void do_push();
    Hyp nh[$]; ent_t e; int c, lo, hi; bit anyd, anya; Hyp g;
    if (!push_v) return;
    push_v = 0;
    if (!built(0)) begin ev_apb(2, 0, 1, 2); return; end
    c = cap(0);
    e.d = push_d; e.u = push_u; e.e = mc + WE; e.l = INF; e.s = 1;
    if (dirty[0]) begin dp[0] = 1; if (zhi[0] < c) zhi[0]++; ev_apb(2, 0, 1, 2); return; end
    if (ql[0]) begin
      if (lhi(0) >= c) ev_apb(2, 0, 1, 2);
      if (qhi[0] < c) qhi[0]++;
      return;
    end
    if (c == 0) begin ev_apb(2, 0, 1, 2); return; end
    foreach (hy[0][i]) begin
      if (z[0]) begin
        if (!hy[0][i].zacc && !push_m) nh.push_back(hy[0][i].dup());     // dropped during the soft reset of the FIFO
        g = hy[0][i];
        if (g.w.size() < c) begin
          if (g.zacc && hhi(0, g) >= c) begin nh.push_back(g.dup()); anyd = 1; end       // the place of a sent word is possibly not seen yet: dropped
          g.zacc = 1; g.w.push_back(e);
        end else anyd = 1;
        nh.push_back(g);
      end else begin
        lo = hlo(0, hy[0][i]); hi = hhi(0, hy[0][i]);
        if (push_m) nh.push_back(hy[0][i].dup());
        if (lo >= c) begin anyd = 1; nh.push_back(hy[0][i]); end
        else if (hi < c) begin anya = 1; hy[0][i].w.push_back(e); nh.push_back(hy[0][i]); end
        else begin
          anyd = 1; anya = 1; cnt_br++;
          g = hy[0][i].dup(); nh.push_back(g);
          hy[0][i].w.push_back(e); nh.push_back(hy[0][i]);
        end
      end
    end
    if (z[0]) begin if (zhi[0] >= c || anyd) ev_apb(2, 0, 1, 2); end
    else if (anyd) ev_apb(2, !anya && !push_m, 1, 2);
    hy[0] = nh;
    merge(0);
  endfunction

  // ---------------------------------------------------------------- cause adoption: value of cause b before the previous edge
  function void adopt(int b, bit v);
    int k;
    if (v) begin
      for (int i = evq[b].size() - 1; i >= 0; i--)
        if (evq[b][i].solo && !evq[b][i].taint && evq[b][i].e <= ac - 1) begin evq[b].delete(i); p_may[b] = p_must[b]; end
    end else begin
      foreach (evq[b][i]) if (!evq[b][i].taint && evq[b][i].e <= ac - 1) evq[b][i].e = ac;
    end
    r_lo[b] = p_must[b] | (v & ~p_clr[b]);
    r_hi[b] = p_may[b] | p_must[b] | (v & ~p_clr[b]);
  endfunction

  localparam logic [8:0] M_TX = 9'b0_1110_0111, M_RX = 9'b1_1111_1000;
  function void chk_int(int id, logic o, logic [8:0] m);
    logic [8:0] l, h, c;
    l = p_lo[8:0] & p_en & m; h = p_hi[8:0] & p_en & m;
    if (o === 1'b1 && h == 0) bad(id, $sformatf("pin=1 expected=0 enable=%h", p_en));
    else if (o !== 1'b1 && l != 0) bad(id, $sformatf("pin=%b expected=1 causes=%h enable=%h", o, l, p_en));
    else if ((l != 0) == (h != 0)) n_ok[id]++;
    else n_open[id]++;
    if (o === 1'b0 && l == 0) begin
      for (int b = 0; b < 9; b++) if (h[b]) begin adopt(b, 0); p_lo[b] = 0; p_hi[b] = 0; end
    end else if (o === 1'b1 && l == 0 && $countones(h) == 1) begin
      for (int b = 0; b < 9; b++) if (h[b]) begin adopt(b, 1); p_lo[b] = 1; end
    end
  endfunction

  // ---------------------------------------------------------------- APB clock domain
  function void apb_reset();
    for (int i = 0; i < 256; i++) begin sh[i] = 0; shu[i] = 0; end
    for (int a = 0; a < 16'h400; a += 4) if (tab_known(16'(a))) sh[a >> 2] = tab_reset(16'(a)) & tab_rw(16'(a));
    for (int b = 0; b < NB; b++) clr_ac[b] = -1000;
    r_lo = 0; r_hi = 0; p_lo = 0; p_hi = 0; p_clr = 0; p_may = 0; p_must = 0; p_en = 0; inj_d = 0; pin_v = 0;
    for (int b = 0; b < NB; b++) evq[b].delete();
    fired = 0;  rd_v = 0; err_prev = 0; err_open = 0; push_v = 0; arel = 0; sel_ac = -100;
    may_ac[0] = 0; may_ac[1] = 0;
  endfunction
  function void unit_reset(int u);
    ent_t e;
    mk[u].delete(); e.d = '1; e.u = 0; e.e = -INF; e.l = -INF; e.s = 0; mk[u].push_back(e); mkb[u] = 0;
    if (u == 0) begin mu.delete(); e.d = 0; mu.push_back(e); end
    st[u] = F_OFF; z[u] = 0; zhi[u] = 0; dirty[u] = 0; dp[u] = 0; stop_p[u] = 0; rst_p[u] = 0; stop_s[u] = -1; stop_l[u] = INF;
    load_s[u] = -1; load_l[u] = INF; load_e[u] = INF; bo_e[u] = -INF; bo_l[u] = -INF; bo_s[u] = -1; hcr[u] = 0; hdn[u] = 0;
    lbs[u] = 2'b01; lbn[u] = 2'b01; rs[u] = 0; rs2[u] = 0; opn[u] = 0;
    off_c[u] = mc; ns[u] = 0; late[u] = 0; xpn[u] = 0; zsl[u] = 0; qlo[u] = 0; qhi[u] = 0; ql[u] = 0; wls[u] = 0; tr_c[u] = mc; start_c[u] = -1; ina[u] = 0;
    for (int b = 0; b < NB; b++) begin last_ac[u][b] = -1000; last_mc[u][b] = -1000; end
    single(u, 0);
  endfunction
  function void full_reset(); unit_reset(0); unit_reset(1); broken = 0; endfunction
  function void one_domain();
    // DEC-007: the pointers are inconsistent until the global soft reset
    if (!broken) begin broken = 1; golost(0); golost(1); for (int k = 0; k < 2; k++) begin lbs[k] = 2'b11; lbn[k] = 2'b11; end end
  endfunction
  function void init_state();
    for (int i = 0; i < 8; i++) ac_h[i] = 0;
    ac = 0; mc = 0; mrel = 0; hcnt = 0; push_m = 0; push_d = 0; push_u = 0; nodata = 0; lbhid = 0; idle_ok = 0; oo = 0;
    clo = 0; chi = 0; fired_s = 0; firedm = 0; fnz = 0; funk = 0; fany = 0; fm0 = 1; fm1 = 0; rd_kind = 0; rd_open = 0; rd_a = 0;
    rd_lo = 0; rd_hi = 0; rd_en = 0;
    for (int i = 0; i < HL; i++) begin h_sdo[i] = 0; h_sdi[i] = 0; end
    for (int i = 0; i < 4; i++) begin ob[i] = 0; rb[i] = 0; rbu[i] = 0; end
    for (int u = 0; u < 2; u++) begin
      h_ob[u] = 0; h_ow[u] = 0; h_oboe[u] = 0; h_owoe[u] = 0; h_ib[u] = 0; h_iw[u] = 0; tra[u] = 0; tol[u] = 0; fin[u] = 0;
      bi[u] = 0; sl[u] = 0; sb[u] = 0; aed[u] = 0; wap[u] = 0; tp1[u] = 0; tp2[u] = 0; tk_c[u] = 0; sm_c[u] = 0; ed_c[u] = 0;
      te1[u] = 0; te2[u] = 0; pre_e[u] = 0; hb_e[u] = 0; hb_l[u] = 0; zmc0[u] = 0; zac0[u] = 0; zst[u] = 0; zcnt[u] = 0;
      zfl[u] = 0; stop_e[u] = 0; pre[u] = 0;
    end
    h_soe = 0;
    apb_reset(); full_reset();
  endfunction
  // time of the last fall of each reset, -1 until the fall is seen: the outputs are not judged in the instant of the fall
  realtime rf_a = 0, rf_m = 0;
  function void rst_apb();
    rf_a = $realtime;
    apb_reset();
    if (i_rst_n_mclk === 1'b0 || mrel < 2) full_reset(); else one_domain();
    publish();
  endfunction
  function void rst_mclk();
    rf_m = $realtime;
    mrel = 0;
    if (i_rst_n_apb === 1'b0 || arel < 2) full_reset(); else one_domain();
  endfunction

  function logic [NB-1:0] cont_may();
    logic [NB-1:0] m; m = 0;
    for (int u = 0; u < 2; u++) if (built(u)) begin
      if (z[u] || dirty[u] || st[u] == F_LOST || ac <= may_ac[u] || (ql[u] && st[u] != F_OFF)) begin
        if (u == 0) m |= 13'b0_0110_1110_0010; else m |= 13'b1_1001_1111_0000;
      end
      if (hdn[u] && st[u] != F_OFF && HUNG_EN != 0 && cfg[u].tmo > 0 && mc >= hb_e[u] + 2 * 256 * cfg[u].tmo - 4)
        m |= u == 0 ? 13'b0_0100_0100_0000 : 13'b1_0000_0100_0000;
    end else if (u == 0) begin
      m[0] = 1;
    end else m[3] = 1;
    if (RX_EN != 0 && rx_ahead()) begin
      if (sh[2][4]) m[7] = 1;
      if (cfg[1].nfrm > 0) m[8] = 1;
      if (cfg[1].aut) m[4] = 1;
      else if (fast()) foreach (hy[1][i]) if (!hy[1][i].err && hy[1][i].w.size() + hy[1][i].p.size() + cfg[1].nl > DEPTH * cfg[1].nl - cfg[1].nl) m[4] = 1;    // full
    end
    if (ac - sel_ac < 12) m[7] = 1;
    if (AUD_EN == 0) m[8] = 0;
    if (HUNG_EN == 0) begin m[6] = 0; m[10] = 0; m[12] = 0; end
    return m;
  endfunction

  function logic [31:0] merge_lanes(logic [31:0] o, logic [31:0] n, logic [3:0] s);
    for (int i = 0; i < 4; i++) if (s[i]) o[8*i+:8] = n[8*i+:8];
    return o;
  endfunction
  // bits of a register whose feature is absent: shadow or 0 is accepted
  function logic [31:0] absent(int i);
    logic [31:0] m; int u, r; m = 0;
    if (i == 2) return (LPBK_EN != 0 && both()) ? 32'h0 : 32'h100;
    if (i < 64) return 0;
    u = i >= 128 ? 1 : 0; r = i - (u != 0 ? 128 : 64);
    if (!built(u)) return '1;
    case (r)
      R_CTRL: begin
        if (MASTER_EN == 0) m |= 32'h50;
        if (ONDEM_EN == 0) m |= 32'h40;
        if (TRI_EN == 0 || u == 1) m |= 32'h1100;
        if (DMA_EN == 0) m |= 32'h200;
        if (AUD_EN == 0) m |= 32'hC00;
        if (!both()) m |= 32'h2020;
      end
      R_FRAME: begin if (PACK_EN == 0) m |= 32'h10; if (FMT_EXT_EN == 0) m |= 32'h3F07; end
      R_SYNC: if (FMT_EXT_EN == 0) m = '1;
      R_CLK: if (MASTER_EN == 0) m = '1;
      R_MASK: m = MAX_SLOTS >= 32 ? 32'h0 : ~32'((64'd1 << MAX_SLOTS) - 1);
      R_FIFO: m = 0;
      R_TMO: if (HUNG_EN == 0) m = '1;
      R_LINE: m = LINE_EN == 0 ? 32'hFFFF_FFFF : ~32'((1 << lines(u)) - 1);
      R_SIL: if (AUD_EN == 0) m = '1;
      default: m = 0;
    endcase
    return m;
  endfunction
  function logic [31:0] cap_val();
    logic [31:0] v; v = 0;
    v[0] = TX_EN != 0; v[1] = RX_EN != 0;
    v[6:4] = TX_EN != 0 ? 3'(TX_LINES) : 3'd0; v[10:8] = RX_EN != 0 ? 3'(RX_LINES) : 3'd0;
    v[15:12] = 4'($clog2(DEPTH)); v[21:16] = FMT_EXT_EN != 0 ? 6'(MAX_SLOTS) : 6'd2;
    v[24] = PACK_EN != 0; v[25] = MASTER_EN != 0; v[26] = ONDEM_EN != 0; v[27] = TRI_EN != 0; v[28] = HUNG_EN != 0;
    v[29] = DMA_EN != 0; v[30] = FMT_EXT_EN != 0;
    return v;
  endfunction
  function bit busy_lo(int u);
    if (!built(u)) return 0;
    if (en(u)) return 1;
    if (z[u] && (mc < zmc0[u] + 2 || ac < zac0[u] + 2)) return 1;
    return ac < bo_e[u];
  endfunction
  function bit busy_hi(int u);
    if (!built(u)) return en(u);
    return en(u) || z[u] || broken || ac < bo_l[u];
  endfunction

  // prediction of a read at this edge; the state is the one before the edge
  function void predict(logic [15:0] a, bit alias_);
    int i, u; logic [31:0] v, x; logic [NB-1:0] l, h; int c;
    i = ix(a); rd_v = 1; rd_a = a; rd_open = alias_; rd_kind = 0; rd_lo = 0; rd_hi = 0;
    if (!tab_known(16'({a[9:2], 2'b00}))) return;
    v = sh[i]; x = shu[i] | (absent(i) & v);
    rd_lo = v & ~x & tab_rw(a); rd_hi = (v | x) & tab_rw(a);
    if (i == 0) begin rd_lo = tab_reset(a); rd_hi = rd_lo; end
    else if (i == 1) begin
      rd_lo = cap_val(); rd_hi = rd_lo;
      // on-demand and tri-state without the part they need: built parameter or absence is accepted
      if (MASTER_EN == 0) rd_lo[26] = 0;
      if (TX_EN == 0) rd_lo[27] = 0;
      if (FMT_EXT_EN == 0) begin rd_hi[21:16] |= 6'(MAX_SLOTS); rd_lo[21:16] &= 6'(MAX_SLOTS); end
    end else if (i == 8) begin
      rd_lo = {29'd0, LPBK_EN != 0, AUD_EN != 0, LINE_EN != 0}; rd_hi = rd_lo;
      if (!both()) rd_lo[2] = 0;
    end else if (i == 3) begin
      rd_kind = 4;
      rd_lo[0] = busy_lo(0); rd_hi[0] = busy_hi(0); rd_lo[1] = busy_lo(1); rd_hi[1] = busy_hi(1);
      rd_lo[4] = |(r_lo[8:0] & sh[CFG_IRQ_EN][8:0]); rd_hi[4] = |(r_hi[8:0] & sh[CFG_IRQ_EN][8:0]);
    end else if (i == 4) begin
      rd_kind = 1; rd_lo[8:0] = r_lo[8:0]; rd_hi[8:0] = r_hi[8:0]; rd_en = 13'h1FF;
    end else if (i == 7) begin
      rd_kind = 2; rd_en = {4'd0, sh[CFG_IRQ_EN][8:0]};
      rd_lo[8:0] = r_lo[8:0] & rd_en[8:0]; rd_hi[8:0] = r_hi[8:0] & rd_en[8:0];
    end else if (i == bs(0, R_STS) || i == bs(1, R_STS)) begin
      u = i >= 128 ? 1 : 0; rd_kind = 3; c = cap(u);
      l = r_lo; h = r_hi;
      rd_lo[0] = busy_lo(u); rd_hi[0] = busy_hi(u);
      rd_lo[4] = l[u != 0 ? 11 : 9]; rd_hi[4] = h[u != 0 ? 11 : 9]; rd_lo[5] = l[u != 0 ? 12 : 10]; rd_hi[5] = h[u != 0 ? 12 : 10];
      foreach (hy[u][j]) begin hy[u][j].slo = hlo(u, hy[u][j]); hy[u][j].shi = hhi(u, hy[u][j]); end
      rd_lo[27:16] = 12'(llo(u)); rd_hi[27:16] = 12'(lhi(u));
    end else if (i == bs(1, 7)) begin
      rd_kind = 5; rd_pop();
    end
  endfunction
  // read of the receive data register: one word leaves the FIFO
  bit zpop;
  function void rd_pop();
    Hyp nh[$]; Hyp g; ent_t m; int a, b;
    if (!built(1)) begin rd_kind = 0; rd_lo = 0; rd_hi = 0; return; end
    if (z[1] || dirty[1] || broken) begin
      rd_open = 1;
      // the read may have taken a word that was stored after the flush: the content is not known when the flush is over
      if (z[1] && (pre[1] || lhi(1) > 0)) zpop = 1;
      return;
    end
    if (ql[1]) begin
      rd_open = 1;
      if (qlo[1] > 0) qlo[1]--;
      return;
    end
    // a word whose place in a full FIFO is not decided yet may already be read
    if (pre[1] && ac >= pre_e[1]) foreach (hy[1][i]) if (hy[1][i].we(ac) == 0) begin rd_open = 1; goql(1); return; end
    m.d = 1; m.u = 0; m.e = mc + WE; m.l = INF; m.s = 2;
    foreach (hy[1][i]) begin
      a = hy[1][i].wl(ac); b = hy[1][i].we(ac);
      if (b == 0 || a == 0) begin
        g = b == 0 ? hy[1][i] : hy[1][i].dup();
        g.rd = 0; g.ru = 0; g.rv = 1; nh.push_back(g);
        if (b != 0) cnt_br++;
      end
      if (b != 0) begin
        g = hy[1][i]; g.rd = g.w[0].d; g.ru = g.w[0].u; g.rv = 1;
        void'(g.w.pop_front()); g.p.push_back(m); nh.push_back(g);
      end
    end
    hy[1] = nh;
  endfunction

  // compare the read data with the prediction of the previous edge
  function void check_read(logic [31:0] o);
    logic [31:0] w, t; int i, u, v, c; Hyp nh[$]; bit f, e, okf; string s; int kn;
    i = ix(rd_a); u = i >= 128 ? 1 : 0;
    if (rd_open) begin n_open[rd_kind == 5 ? 8 : 3]++; return; end
    if (rd_kind == 5) begin
      kn = hy[1].size();
      if (ql[1] || dirty[1] || kn == 0) begin n_open[8]++; return; end     // content lost since the read
      foreach (hy[1][j]) if (!hy[1][j].rv) begin n_open[8]++; return; end
      foreach (hy[1][j]) if (((hy[1][j].rd ^ o) & ~hy[1][j].ru) == 0) nh.push_back(hy[1][j]);
      s = $sformatf("read=%h expected=%h unknown=%h choices=%0d", o, hy[1][0].rd, hy[1][0].ru, kn);
      if (nh.size() == 0) begin
        if (tol[1]) begin n_open[8]++; golost(1); return; end
        bad(8, s); goql(1);
      end else begin
        if (kn > 1 || nh[0].ru != 0) n_open[8]++; else n_ok[8]++;
        hy[1] = nh; foreach (hy[1][j]) hy[1][j].rv = 0;
        merge(1);
      end
      return;
    end
    t = o;
    if (rd_kind == 1 || rd_kind == 2) t[8:0] = 0;
    if (rd_kind == 3) t &= ~32'h0FFF_0037;
    if (rd_kind == 4) t &= ~32'h13;
    w = rd_kind == 0 ? ((o & ~rd_hi) | (~o & rd_lo)) : t;
    begin if (w == 0) n_ok[3]++; else bad(3, $sformatf("address=%h read=%h expected bits: must be 1 %h, may be 1 %h", rd_a, o, rd_kind == 0 ? rd_lo : 0,
                               rd_kind == 0 ? rd_hi : o & ~t)); end
    if (rd_kind == 0 && w == 0 && shu[i] != 0) begin sh[i] = o & tab_rw(rd_a); shu[i] = 0; end
    if (rd_kind == 1 || rd_kind == 2)
      for (int b = 0; b < 9; b++) if (rd_en[b]) begin
        cause_chk(b, o[b], rd_lo[b], rd_hi[b], rd_a);
        if (rd_lo[b] != rd_hi[b]) adopt(b, o[b]);
      end
    if (rd_kind == 3 && built(u)) begin
      cause_chk(u != 0 ? 11 : 9, o[4], rd_lo[4], rd_hi[4], rd_a); if (rd_lo[4] != rd_hi[4]) adopt(u != 0 ? 11 : 9, o[4]);
      cause_chk(u != 0 ? 12 : 10, o[5], rd_lo[5], rd_hi[5], rd_a); if (rd_lo[5] != rd_hi[5]) adopt(u != 0 ? 12 : 10, o[5]);
    end
    if (rd_kind == 3) busy_chk(u, o[0], rd_lo[0], rd_hi[0]);
    if (rd_kind == 4) begin
      busy_chk(0, o[0], rd_lo[0], rd_hi[0]); busy_chk(1, o[1], rd_lo[1], rd_hi[1]);
      if (rd_lo[4] != rd_hi[4]) n_open[6]++;
      else begin if (o[4] == rd_hi[4]) n_ok[6]++; else bad(6, $sformatf("i2s_sts.irq=%b expected=%b", o[4], rd_hi[4])); end
    end
    if (rd_kind == 3) begin
      v = int'(o[27:16]); e = o[1]; f = o[2]; c = cap(u);
      s = $sformatf("unit=%0d level=%0d empty=%b full=%b expected level [%0d,%0d] capacity=%0d", u, v, e, f, rd_lo[27:16], rd_hi[27:16], c);
      if (!built(u)) begin begin if (v == 0 && !f) n_ok[7]++; else bad(7, s); end return; end
      if (broken || c == 0) begin n_open[7]++; return; end
      if (ql[u]) begin
        begin if (v >= int'(rd_lo[27:16]) && v <= int'(rd_hi[27:16]) && !(e && rd_lo[27:16] != 0) && !(e && f)) n_ok[7]++; else bad(7, s); end
        ql_level(u, v);
        return;
      end
      foreach (hy[u][j]) begin
        okf = v >= hy[u][j].slo && v <= hy[u][j].shi;
        if (e && hy[u][j].slo > 0) okf = 0;
        if (!e && hy[u][j].shi == 0) okf = 0;
        if (f && hy[u][j].shi < c) okf = 0;
        if (!f && hy[u][j].slo >= c) okf = 0;
        if (okf) nh.push_back(hy[u][j]);
      end
      if (nh.size() == 0) begin
        if (tol[u]) begin n_open[7]++; golost(u); return; end
        bad(7, s); goql(u); qlo[u] = 0; qhi[u] = c; ql_level(u, v);
      end else begin
        if (rd_lo[27:16] == rd_hi[27:16]) n_ok[7]++; else n_open[7]++;
        if (nh.size() != hy[u].size()) begin hy[u] = nh; merge(u); end
      end
    end
  endfunction
  // a level read while the content is not known
  function void ql_level(int u, int v);
    ent_t e; bit q;
    if (z[u] || dirty[u] || broken) return;
    q = ac > last_ac[u][0] + WLA + 3 && mc > last_mc[u][0] + MSL + 2;      // no word in flight
    if (!q) return;
    if (st[u] == F_OFF && bo_s[u] < 0) begin
      single(u, 0); e.d = 0; e.u = '1; e.e = -INF; e.l = -INF; e.s = 0;
      repeat (v) hy[u][0].w.push_back(e);
    end else if (v == 0 && (st[u] == F_RUN || st[u] == F_ARM)) qexit(u);
  endfunction
  function void cause_chk(int b, bit o, bit lo, bit hi, logic [15:0] a);
    if (o && !hi) bad(4, $sformatf("bit=%0d address=%h read=1", b, a));
    else if (!o && lo) bad(5, $sformatf("bit=%0d address=%h read=0", b, a));
    else if (lo != hi) n_open[o ? 4 : 5]++;
    else n_ok[o ? 5 : 4]++;
    if (o && !hi) begin r_lo[b] = !p_clr[b]; r_hi[b] = r_lo[b]; end
    if (!o && lo) begin r_lo[b] = p_must[b]; r_hi[b] = p_may[b] | p_must[b]; end
  endfunction
  function void busy_chk(int u, bit o, bit lo, bit hi);
    if (lo != hi) n_open[6]++;
    else begin if (o == hi) n_ok[6]++; else bad(6, $sformatf("unit=%0d busy=%b expected=%b", u, o, hi)); end
    if (!o && built(u) && !en(u) && !rst_p[u]) begin
      if (st[u] == F_LOST || (st[u] != F_OFF && stop_p[u] && mc >= stop_l[u])) begin
        if (st[u] == F_LOST) last_ac[u][0] = ac;
        rst_p[u] = 0; eng_off(u); bo_l[u] = ac; bo_s[u] = -1;
      end
      if (st[u] == F_OFF && (bo_l[u] == INF || bo_l[u] > ac)) begin bo_l[u] = ac; bo_s[u] = -1; end
      if (z[u] && lo != hi) begin
        zone_end(u); may_ac[u] = ac + 3;
        if (broken && !z[0] && !z[1] && gz) begin broken = 0; gz = 0; single(0, 0); single(1, 0); end
      end
    end
  endfunction
  bit gz;       // the global soft reset after a reset of one domain

  function void write(logic [15:0] a, logic [31:0] d, logic [3:0] s, bit maybe);
    int i, u, r; logic [31:0] o, n, t, wd; logic [NB-1:0] c; ent_t x;
    i = ix(a); t = tab_rw(a);
    if (!tab_known(16'({a[9:2], 2'b00}))) return;
    o = sh[i]; n = (merge_lanes(o, d, s) & t) | (o & ~t); wd = merge_lanes(32'd0, d, s);
    if (maybe) begin
      // not clear whether the write is taken: changed bits are not known until read
      shu[i] |= (o ^ n);
      if (tab_w1c(a) != 0) begin r_lo[8:0] = i == 4 ? r_lo[8:0] & ~wd[8:0] : r_lo[8:0]; end
      if (tab_wo(a) != 0 || i == bs(0, R_CTRL) || i == bs(1, R_CTRL) || i == 2 || i == bs(0, R_LINE) || i == bs(1, R_LINE)) begin
        golost(0); golost(1);
      end
      return;
    end
    u = i >= 128 ? 1 : 0; r = i - (u != 0 ? 128 : 64);
    if (i >= 64 && r == R_LINE) begin
      sh[i] = n; shu[i] &= ~merge_lanes(0, '1, s);
      if (LINE_EN == 0) begin if (built(u)) goql(u); end
      else begin
        if (st[u] != F_OFF && built(u) && cfg[u].lm != lmask(u)) golost(u);
        w_zone(u, 0);
      end
      return;
    end
    if (i >= 64 && r != R_CTRL && r != R_MASK && r != R_FIFO && r != R_STS && r != 7 && n != o && built(u) && en(u) &&
        load_s[u] > 0 && mc < load_l[u] && st[u] != F_OFF && n_on(u) == 0) begin
      sh[i] = n; lbn[u] = 2'b11; golost(u); return;      // configuration changed while the snapshot is on its way
    end
    sh[i] = n; shu[i] &= ~merge_lanes(0, '1, s);
    case (i)
      2: begin
        if (n[4] != o[4]) begin
          sel_ac = ac;
          foreach (evq[7][j]) evq[7][j].must = 0;
        end
        if (wd[0]) begin
          if (broken) gz = 1;
          w_zone(0, 1, 1); w_zone(1, 1, 1);
        end
      end
      4: begin c = {4'd0, wd[8:0]}; do_clr |= c; end
      64, 128: begin
        if (!built(u)) return;
        if (u == 0 && AUD_EN != 0 && n[11] != o[11]) begin x.d = 32'(n[11]); x.u = 0; x.e = mc + 1; x.l = INF; x.s = 2; mu.push_back(x); end
        if (n[0] && !o[0]) w_start(u);
        if (!n[0] && o[0]) w_stop(u);
        if (wd[1]) w_zone(u, 1); else if (wd[2]) w_zone(u, 0);
      end
      default: begin
        if (i >= 64 && r == R_MASK && built(u) && n != o) begin x.d = n; x.u = 0; x.e = mc + 1; x.l = INF; x.s = MKA; mk[u].push_back(x); end
        if (i >= 64 && r == R_STS) begin c = 0; c[u != 0 ? 11 : 9] = wd[4]; c[u != 0 ? 12 : 10] = wd[5]; do_clr |= c; end
        if (i == bs(0, 7)) begin
          push_v = 1; push_m = s == 0; push_d = wd; push_u = ~merge_lanes(0, '1, s);
        end
      end
    endcase
  endfunction
  logic [NB-1:0] do_clr;

  function void age_apb();
    Hyp h; int j;
    for (int u = 0; u < 2; u++) begin
      if (stop_s[u] > 0) begin stop_s[u]--; if (stop_s[u] == 0) begin stop_l[u] = mc + SD + 5; stop_s[u] = -1; end end
      if (load_s[u] > 0 && !z[u]) begin load_s[u]--; if (load_s[u] == 0) begin load_l[u] = mc + LDM; load_s[u] = -1; end end
      foreach (mk[u][i]) if (mk[u][i].s > 0) begin mk[u][i].s--; if (mk[u][i].s == 0) mk[u][i].l = mc + MKM; end
      if (z[u] && zfl[u]) begin                 // soft reset: an event of the unit may be lost until the reset is complete
        for (int b = 0; b < NB; b++) foreach (evq[b][i]) if (evq[b][i].id == u) evq[b][i].must = 0;
        r_lo[u == 0 ? 9 : 11] = 0; r_lo[u == 0 ? 10 : 12] = 0;
      end
      if (z[u] && zst[u] != 1) begin
        zcnt[u]--;
        if (zcnt[u] == 0) begin
          if (zst[u] == 0) begin zst[u] = 1; zcnt[u] = Z1M; end
          else begin
            zone_end(u);
            if (broken && gz && !z[0] && !z[1]) begin
              broken = 0; gz = 0;
              if (st[0] == F_LOST && !en(0)) st[0] = F_OFF;
              if (st[1] == F_LOST && !en(1)) st[1] = F_OFF;
              for (int k = 0; k < 2; k++) if (st[k] == F_OFF) begin single(k, 0); bo_e[k] = ac; bo_l[k] = ac; bo_s[k] = -1; end
            end
          end
        end
      end
    end
    foreach (mu[i]) if (mu[i].s > 0) begin mu[i].s--; if (mu[i].s == 0) mu[i].l = mc + SD + 3; end
    foreach (hy[0][i]) begin
      h = hy[0][i]; j = h.w.size() - 1;
      while (j >= 0 && h.w[j].s > 0) begin h.w[j].s--; if (h.w[j].s == 0) h.w[j].l = mc + WLM; j--; end
      while (h.p.size() > 0 && h.p[0].l < ac - 1) void'(h.p.pop_front());
    end
    foreach (hy[1][i]) begin
      h = hy[1][i];
      foreach (h.p[k]) if (h.p[k].s > 0) begin h.p[k].s--; if (h.p[k].s == 0) h.p[k].l = mc + WLM; end
      while (h.p.size() > 0 && h.p[0].l < tp2[1] - 50) void'(h.p.pop_front());
    end
    // pops of the receive side seen for certain are removed late, because a frame decision looks back
  endfunction

  function void apb_step();
    logic [NB-1:0] smust, smay, clr; bit acc, err, e_any; int lo0, hi0, lo1, hi1; bit rdy, done_now;
    if (i_rst_n_apb === 1'b1) rf_a = -1;
    if (i_rst_n_apb !== 1'b1 || arel < 2) begin
      if (i_rst_n_apb === 1'b1) arel++;
      if (i_rst_n_apb === 1'b1 || rf_a >= 0 && $realtime > rf_a) begin if (o_int_i2s === 1'b0 && o_int_i2s_tx === 1'b0 && o_int_i2s_rx === 1'b0 && o_apb_pready === 1'b0) n_ok[14]++; else bad(14,
            "APB outputs in reset"); end
      fired = 0; 
      ac++;
    end else begin
      rdy = o_apb_pready === 1'b1;
      acc = i_apb_psel === 1'b1 && i_apb_penable === 1'b1;
      // 1. observations of the state before the previous edge
      if (pin_v) begin
        chk_int(10, o_int_i2s, 9'h1FF); chk_int(11, o_int_i2s_tx, M_TX); chk_int(12, o_int_i2s_rx, M_RX);
      end
      err = i_slverr_en === 1'b1 && ((i_apb_pwrite === 1'b1 && i_apb_pstrb !== 4'hF) || i_apb_paddr[1:0] != 0 ||
                                     (i_protect_en === 1'b1 && i_apb_pprot[1] === 1'b1));
      done_now = 0;
      if (acc && fired) begin
        done_now = 1;
        begin if (rdy) n_ok[1]++; else bad(1, "no PREADY one cycle after the first access cycle"); end
        if (rdy) begin
          if (i_slverr_en !== 1'b1 && err_open) n_open[2]++;
          else begin if (o_apb_pslverr === 1'b0) n_ok[2]++; else bad(2, $sformatf("PSLVERR=%b expected=0 address=%h", o_apb_pslverr, i_apb_paddr)); end
          if (rd_v) check_read(o_apb_prdata);
        end
        rd_v = 0; fired = 0;
      end else if (acc && err) begin
        begin if (rdy) n_ok[1]++; else bad(1, "no PREADY in the first access cycle of a rejected access"); end
        begin if (o_apb_pslverr === 1'b1) n_ok[2]++; else bad(2, $sformatf("PSLVERR=%b expected=1 address=%h", o_apb_pslverr, i_apb_paddr)); end
        err_open = 1;
      end
      // 2. transmit push of the write one cycle before
      do_clr = 0;
      // 3. set conditions from the state before this edge
      smust = 0; smay = cont_may();
      lo0 = llo(0); hi0 = lhi(0) + (push_v ? 1 : 0); lo1 = llo(1); hi1 = lhi(1);
      if (built(0) && !broken) begin smust[0] = hi0 <= wm(0); smay[0] |= lo0 <= wm(0); end else smay[0] = 1;
      if (built(1) && !broken) begin smust[3] = lo1 >= wm(1); smay[3] |= hi1 >= wm(1); end else smay[3] = 1;
      if (shu[bs(0, R_FIFO)] != 0) begin smust[0] = 0; smay[0] = 1; end
      if (shu[bs(1, R_FIFO)] != 0) begin smust[3] = 0; smay[3] = 1; end
      smust[8:0] |= sh[CFG_IRQ_INJ][8:0] & ~inj_d;
      inj_d = sh[CFG_IRQ_INJ][8:0];
      ac++;
      if (push_v) begin ac--; do_push(); ac++; end
      // 4. register access in the first access cycle
      if (!acc) fired = 0;
      else if (!err && !fired && !done_now) begin
        begin if (!rdy) n_ok[1]++; else bad(1, "PREADY without the wait state"); end
        ac--;
        fired = 1; rd_v = 0;
        begin
          bit al, sec;
          al = i_apb_paddr[15:10] != 0; sec = i_protect_en === 1'b1 && i_apb_pprot[1] === 1'b1;
          if (i_apb_paddr[1:0] != 0) begin
            if (i_apb_pwrite !== 1'b1) begin rd_v = 1; rd_kind = 0; rd_lo = 0; rd_hi = 0; rd_open = 0; rd_a = 16'h03FC; end
          end else if (i_apb_pwrite === 1'b1) begin
            if (al || sec) begin if (tab_known({6'd0, i_apb_paddr[9:0]})) write({6'd0, i_apb_paddr[9:0]}, i_apb_pwdata, i_apb_pstrb, 1); end
            else write(i_apb_paddr, i_apb_pwdata, i_apb_pstrb, 0);
          end else begin
            predict({6'd0, i_apb_paddr[9:0]}, al || sec);
            if ((al || sec) && rd_kind == 5) goql(1);
            if (rd_kind == 5 && rd_open && (al || sec)) qlo[1] = 0;
          end
        end
        ac++;
        if (rdy) begin fired = 0; rd_v = 0; end
      end
      clr = do_clr;
      // 5. event windows that contain this edge
      for (int b = 0; b < NB; b++) begin
        e_any = 0;
        if (clr[b]) clr_ac[b] = ac;
        for (int i = 0; i < evq[b].size(); i++) if (evq[b][i].e <= ac) begin
          if (evq[b][i].e == ac) begin
            evq[b][i].solo = !r_hi[b] && !e_any && !smay[b] && !smust[b];
            for (int j = 0; j < evq[b].size(); j++) if (j != i && evq[b][j].e <= ac) begin evq[b][i].solo = 0; evq[b][j].solo = 0; end
          end else if (smay[b] || smust[b]) evq[b][i].solo = 0;
          smay[b] = 1; e_any = 1;
          if (clr[b] && evq[b][i].e < ac) evq[b][i].taint = 1;
          if (evq[b][i].l <= ac && evq[b][i].must && !evq[b][i].taint) smust[b] = 1;
        end
        for (int i = evq[b].size() - 1; i >= 0; i--) if (evq[b][i].l <= ac) evq[b].delete(i);
      end
      p_lo = r_lo; p_hi = r_hi; p_clr = clr; p_may = smay; p_must = smust; p_en = sh_en_q; pin_v = 1;
      r_lo = smust | (r_lo & ~clr); r_hi = smay | smust | (r_hi & ~clr);
      sh_en_q = sh[CFG_IRQ_EN][8:0];
      age_apb();
    end
    if (i_rst_n_apb !== 1'b1 || arel < 2) sh_en_q = 0;
    publish();
  endfunction
  logic [8:0] sh_en_q;       // enable register before the next edge
  // the levels change on the APB side only at an APB edge, so they are published there for the next edge
  function bit dma_on(int u); return sh[bs(u, R_CTRL)][9]; endfunction
  function bit lvl_ok(int u); return !broken && shu[bs(u, R_FIFO)] == 0; endfunction
  function void publish();
    pub_lo[0] = llo(0); pub_hi[0] = lhi(0) + (push_v && lhi(0) < cap(0) ? 1 : 0);
    pub_lo[1] = llo(1); pub_hi[1] = lhi(1);
  endfunction
  int pub_lo[2], pub_hi[2];
  // ---------------------------------------------------------------- serial side: slots of the transmitter
  function int wpl(int u, logic [31:0] m, bit hi);   // words of one line in one frame
    int n; n = 0;
    for (int i = 0; i < cfg[u].nslot; i++) if (m[i]) n++;
    if (cfg[u].mono) return n > 0 ? 1 : 0;
    if (cfg[u].pack) return hi ? (n + 1) / 2 : n / 2;
    return n;
  endfunction
  function logic [31:0] samp(int u, logic [31:0] w, bit hf, bit isu);   // sample with its first bit in bit 31
    logic [31:0] x; x = w;
    if (cfg[u].pack) begin
      x = hf ? {w[31:16], 16'd0} : {w[15:0], 16'd0};
      if (!cfg[u].align) x = x << (16 - cfg[u].dataw);
    end else if (!cfg[u].align) x = x << (32 - cfg[u].dataw);
    return x & topm(cfg[u].dataw);
  endfunction
  function logic [31:0] topm(int n); return n >= 32 ? 32'hFFFF_FFFF : ~(32'hFFFF_FFFF >> n); endfunction

  // number of words that must be inside the time limits
  function void t_und(int n, int tot);
    if (n > 0) ev(0, 1, n == tot, MSL, te1[0]);
  endfunction
  function bit take_word(Hyp h);     // one word for each line leaves the transmit FIFO
    ent_t m; int k;
    if (h.w.size() < cfg[0].nl) return 0;
    k = 0;
    for (int i = 0; i < 4; i++) if (cfg[0].lm[i]) begin h.cd[i] = h.w[k].d; h.cu[i] = h.w[k].u; k++; end
    repeat (k) void'(h.w.pop_front());
    m.d = k; m.u = 0; m.e = pre[0] ? pre_e[0] : ac + WE; m.l = INF; m.s = MSL;
    h.p.push_back(m);
    return 1;
  endfunction
  function void slot_start(int s);
    Hyp nh[$]; Hyp h, g; int cl, ce, nu, tot, L; bit need, uk, over; bit dead;
    zsl[0] = z[0];                   // a flush that ended before this slot does not touch it
    rel_first(0);
    if (ql[0] || dirty[0]) begin last_ac[0][0] = ac; last_mc[0][0] = mc; pre[0] = 0; qlo[0] = 0; return; end
    nu = 0; tot = 0; L = cfg[0].nl; over = 0;
    foreach (hy[0][i]) begin
      h = hy[0][i]; h.sz = 1; h.se = h.fr && h.on && h.mask[s]; dead = 0;
      if (!h.fr || !h.on) begin h.own = 2; nh.push_back(h); tot++; continue; end
      tot++;
      h.own = cfg[0].tri_ ? int'(h.se) : 1;
      if ((h.err || !h.take && !cfg[0].aut) && cfg[0].tri_) h.own = h.se ? 2 : 0;
      if (h.err && stop_p[0] && !cfg[0].ms) h.own = 2;        // a slave in the error state may stop at once
      if (h.se && !h.err && h.take) begin
        need = cfg[0].mono ? !h.got : cfg[0].pack ? !h.half : 1;
        if (need) begin
          over = wpl(0, h.mask, 1) > DEPTH;
          if ((cfg[0].aut && !over) || cfg[0].ondem && !over) begin
            if (!take_word(h)) dead = 1; else h.sz = 0;
          end else begin
            cl = h.wl(tp2[0] - 3); ce = h.we(mc + 1);
            if (cl < L && ce >= L) begin
              cnt_br++; g = h.dup(); g.err = 1; g.errt = mc; nu++; tot++; if (cfg[0].tri_) g.own = 2; nh.push_back(g);
            end
            if (ce >= L) begin void'(take_word(h)); h.sz = 0; end
            else begin
              if (z[0] && !zfl[0]) begin
                // underrun while a flush is pending: the flush may cancel this error too (REQ-FUNC-027). The rest of the frame is
                // sent without access to the FIFO, or takes new words.
                cnt_br++;
                for (int c = 0; c < 2; c++) begin g = h.dup(); g.take = c != 0; if (cfg[0].tri_) g.own = 2; nh.push_back(g); tot++; end
              end
              h.err = 1; h.errt = mc; nu++; if (cfg[0].tri_) h.own = 2;
            end
          end
          h.got = 1;
        end else h.sz = 0;
        if (!dead && !h.sz) begin
          for (int k = 0; k < 4; k++) begin
            h.sm[k] = samp(0, h.cd[k], h.half, 0); h.su[k] = samp(0, h.cu[k], h.half, 1);
          end
          if (cfg[0].pack) h.half = !h.half;
        end
      end
      if (!dead) nh.push_back(h);
    end
    pre[0] = 0;
    if (nh.size() == 0) begin
      if (tol[0]) begin golost(0); return; end
      bad(9, "a frame was started without the words that it needs"); goql(0); return;
    end
    t_und(nu, tot);
    hy[0] = nh; merge(0);
    if (nu > 0 && cfg[0].aut) goql(0);      // a frame larger than the FIFO failed (10.1): slot order not guaranteed
  endfunction
  function void slot_end(int s);
    Hyp nh[$]; bit ok0, ok1, okl, oe; int kn; logic [31:0] m, e, x; string t; logic [31:0] oexp, om; int od;
    m = topm(cfg[0].slotw); t = "";
    if (ql[0] || dirty[0] || lbhid || nodata || zsl[0]) begin n_open[9]++; zsl[0] = 0; return; end
    kn = hy[0].size();
    x = 0;
    for (int k = 0; k < TX_LINES; k++) x |= ob[k] & m;
    if (cfg[0].lpbk && x == 0) begin
      foreach (hy[0][i]) for (int k = 0; k < 4; k++) if (!hy[0][i].sz && cfg[0].lm[k] && hy[0][i].sm[k] != 0 && fm0) lbhid = 1;
      if (lbhid) begin n_open[9]++; return; end    // loopback: the pins may show no data (U)
    end
    okl = 0;
    foreach (hy[0][i]) begin
      ok0 = 1;
      if (hy[0][i].fr) for (int k = 0; k < TX_LINES; k++) begin
        e = (!hy[0][i].sz && cfg[0].lm[k]) ? hy[0][i].sm[k] : 0;
        if (((ob[k] ^ e) & m & ~((!hy[0][i].sz && cfg[0].lm[k]) ? hy[0][i].su[k] : 0)) != 0) ok0 = 0;
      end else ok0 = x == 0;
      ok1 = fm1 && x == 0;
      if (hy[0][i].fr && !hy[0][i].sz && !fm0) ok0 = 0;
      if (ok0 || ok1) nh.push_back(hy[0][i]);
      if (i == 0) t = $sformatf("slot=%0d line0=%h expected=%h zero=%b frame=%b taken=%b muted=%b%b choices=%0d", s, ob[0] & m,
                                hy[0][0].sz ? 0 : hy[0][0].sm[0], hy[0][0].sz, hy[0][0].fr, hy[0][0].take, fm1, fm0, kn);
    end
    if (nh.size() == 0) begin
      if (tol[0]) begin n_open[9]++; golost(0); return; end
      bad(9, t);
      errs++;
      if (errs >= 2) begin errs = 0; goql(0); end
    end else begin
      errs = 0;
      if (kn > 1 || (fm0 && fm1)) n_open[9]++; else n_ok[9]++;
      if (x != 0 && fm0) begin
        // data seen: the frame is not muted
        foreach (nh[i]) if (nh[i].fr && !nh[i].sz) fm1 = 0;
      end
      hy[0] = nh; merge(0);
    end
    // output enable of the slot
    oe = 0; od = 0;
    foreach (hy[0][i]) begin
      if (cfg[0].lpbk) begin oexp = 0; end
      else if (hy[0][i].own == 2 || (hy[0][i].err && stop_p[0] && !cfg[0].ms)) begin oe = 1; continue; end
      else begin
        oexp = hy[0][i].own == 1 ? m : 0;
        if (cfg[0].padz) oexp &= topm(cfg[0].dataw);
      end
      od++;
      if (((oo ^ oexp) & m) == 0) oe = 1;
    end
    if (ql[0]) return;
    if (od == 0) n_open[13]++;
    else begin if (oe) n_ok[13]++; else bad(13, $sformatf("o_sdo_oe bits of slot %0d = %h expected=%h", s, oo & m, oexp)); end
  endfunction
  int errs;

  // ---------------------------------------------------------------- serial side: slots of the receiver
  function int occr(int n);   // the fullest line decides
    int L; L = cfg[1].nl; return ((n + L - 1) / L) * L;
  endfunction
  function logic [31:0] ralign(logic [31:0] top, bit isu);
    logic [31:0] v; int w;
    w = cfg[1].dataw; v = top & topm(w);
    if (cfg[1].pack) begin
      v = v >> 16;
      if (!cfg[1].align) begin
        v = v >> (16 - w);
        if (cfg[1].sext && v[w-1]) v |= (32'hFFFF << w) & 32'hFFFF;
      end
    end else if (!cfg[1].align) begin
      v = v >> (32 - w);
      if (cfg[1].sext && w < 32 && v[w-1]) v |= 32'hFFFF_FFFF << w;
    end
    return v;
  endfunction
  function void rpush(Hyp h, int s, int e);
    ent_t m;
    for (int k = 0; k < 4; k++) if (cfg[1].lm[k]) begin
      m.d = h.cd[k]; m.u = h.cu[k]; m.e = e; m.l = INF; m.s = s; h.w.push_back(m);
    end
  endfunction
  // last data bit of a slot: the word is complete and is pushed after it (5.1, 5.3, ASM-029)
  function int wpos(); return cfg[1].dataw - 1; endfunction
  // the last data bit of slot s was sampled
  function void rslot(int s);
    Hyp h; int a, na, no; bit nz, uk, f0; logic [31:0] v, vu; bit over;
    na = 0; no = 0; nz = 0; uk = 0;
    for (int k = 0; k < 4; k++) if (cfg[1].lm[k]) begin
      if ((rb[k] & ~rbu[k] & topm(cfg[1].dataw)) != 0) nz = 1;
      if ((rbu[k] & topm(cfg[1].dataw)) != 0) uk = 1;
    end
    last_ac[1][0] = ac; last_mc[1][0] = mc;
    if (z[1] && !zfl[1] && !dirty[1]) goql(1);     // stored, dropped as overrun or removed by the pending flush
    if (ql[1] || dirty[1]) begin
      funk = 1; qlo[1] = 0;
      if (z[1] && dirty[1] && zhi[1] < cap(1)) zhi[1] += cfg[1].nl;
      return;
    end
    foreach (hy[1][i]) begin
      h = hy[1][i]; h.df = 0; h.se = h.on && h.fr && h.mask[s];
      if (h.on && h.fr) no++;
      if (h.se) na++;
      if (!h.se) continue;
      if (h.err || !h.take) funk = 1;
      f0 = !h.got; h.got = 1;
      if (cfg[1].mono && !f0) begin if (nz || uk) funk = 1; continue; end
      for (int k = 0; k < 4; k++) begin
        v = ralign(rb[k], 0); vu = ralign(rbu[k], 1);
        if (cfg[1].pack) begin
          if (!h.half) begin h.cd[k] = v; h.cu[k] = vu; end
          else begin h.cd[k] = {v[15:0], h.cd[k][15:0]}; h.cu[k] = {vu[15:0], h.cu[k][15:0]}; end
        end else begin h.cd[k] = v; h.cu[k] = vu; end
      end
      if (cfg[1].pack) begin h.half = !h.half; if (h.half) continue; end
      if (h.err || !h.take) continue;
      over = wpl(1, h.mask, 1) > DEPTH;
      if ((cfg[1].aut || cfg[1].ondem) && !over) rpush(h, -1, pre[1] ? pre_e[1] : ac + WE);
      else begin
        a = occr(h.w.size() + h.pe(tp2[1] - 3 - SD));
        if (a <= DEPTH * cfg[1].nl - cfg[1].nl) rpush(h, -1, pre[1] ? pre_e[1] : ac + WE);
        else begin h.df = 1; if (!pre[1]) begin pre[1] = 1; pre_e[1] = ac + WE; end end
      end
    end
    over = 0; foreach (hy[1][i]) if (hy[1][i].df) over = 1;
    if (!over) pre[1] = 0;                // the word is in the FIFO now
    else ev(1, 4, 1, -1);                 // no room: overrun from this sample edge on (REQ-FUNC-015, U20), decided in rslot_fin
    if (na > 0) fany = 1;
    if (nz && na == no && na == hy[1].size() && !cfg[1].mono) fnz = 1;
    else if (nz && na > 0 && !cfg[1].mono) funk = 1;
    if (nz && cfg[1].mono && na == no && hy[1].size() == 1 && firstsl) fnz = 1;
    else if (nz && cfg[1].mono) funk = 1;
    if (uk && !nz && na > 0) funk = 1;
    if (na > 0) firstsl = 0;
  endfunction
  bit firstsl;
  // launch edge after the last data bit of a slot: decisions that waited, and the latest time of the words
  function void rslot_fin();
    Hyp nh[$]; Hyp h, g; int b, nu, tot; bit over;
    nu = 0; tot = 0;
    if (ql[1] || dirty[1]) begin rel_ev(1, 4, 0, MSL + SD); return; end
    foreach (hy[1][i]) begin
      h = hy[1][i];
      for (int j = h.w.size() - 1; j >= 0 && h.w[j].s == -1; j--) h.w[j].s = MSL + SD;
      tot++;
      if (h.df) begin
        h.df = 0;
        b = occr(h.w.size() + h.pl(mc + 2));
        if (b <= DEPTH * cfg[1].nl - cfg[1].nl) begin
          cnt_br++; g = h.dup(); rpush(g, MSL + SD, pre_e[1]); nh.push_back(g); tot++;
        end
        h.err = 1; h.errt = mc; nu++;
        if (cfg[1].aut) over = 1;
      end
      nh.push_back(h);
    end
    pre[1] = 0;
    if (nu > 0) rel_ev(1, 4, nu == tot, MSL + SD);
    hy[1] = nh; merge(1);
    if (over) goql(1);
  endfunction

  // ---------------------------------------------------------------- frames
  function void frame_start(int u);
    Hyp nh[$], n2[$], n3[$]; Hyp h, g; int tl, th, j0, need, needl, a, b, nu, tot, i0, n1; bit ce, co, cs0, cs1; bit over;
    if (u == 1) rdef = 0;
    bi[u] = 0; sl[u] = 0; sb[u] = 0; ns[u] = 0; late[u] = 0; xpn[u] = 0; firstsl = u == 1 ? 1 : firstsl;
    if (u == 1) begin fnz = 0; funk = 0; fany = 0; end
    st[u] = F_RUN;
    tl = (cfg[u].ms ? tp2[u] : tp1[u]) - 3 - (u == 1 ? SD : 0); th = mc + 1;
    if (tl < load_e[u] - 2 && load_e[u] != INF) tl = load_e[u] - 2;
    if (u == 0) begin                         // mute at the frame boundary
      for (int k = 0; k < 4; k++) ob[k] = 0;
      oo = 0; fm0 = 0; fm1 = 0; i0 = 0;
      foreach (mu[i]) if (mu[i].l <= tl) i0 = i;
      foreach (mu[i]) if (i >= i0 && mu[i].e <= th) begin if (mu[i].d[0]) fm1 = 1; else fm0 = 1; end
      repeat (i0) void'(mu.pop_front());
    end
    if (z[u] && !zfl[u] && !dirty[u] && !(cfg[u].ms && n_on(u) > 0) && load_s[u] < 0) goql(u);
    // on-demand: the words from before the flush are there until the flush is done (U12), so the frame can have started with them
    if (z[u] && !zfl[u] && !dirty[u] && u == 0 && cfg[0].ondem) goql(0);
    // stopped and enabled again: the unit may have loaded the configuration for the second time before this frame sync
    if (!cfg[u].ms && stop_p[u] && rst_p[u] && mc >= stop_e[u] && (snap(u) != cfg[u] || fs_t[u] > wst[u]) && stop_e[u] > start_c[u] && st0arm[u]) begin
      golost(u); return;
    end
    if (cfg[u].ms && stop_p[u] && stop_l[u] <= tl && !z[u]) bad(17, $sformatf("unit=%0d frame started after the disable", u));
    start_c[u] = mc;
    if (ql[u] || dirty[u]) return;
    // did the unit take part in this frame
    foreach (hy[u][i]) begin
      h = hy[u][i]; h.fr = 0; h.half = 0; h.got = 0; h.df = 0;
      ce = 0; co = 1;                         // ce: may stay out, co: may take part
      if (!h.on) begin
        if (fs_t[u] < load_e[u] || stop_p[u] && stop_l[u] <= tl) co = 0;
        else if (fs_t[u] <= ldl(u) || stop_p[u]) ce = 1;
      end else if (stop_p[u] && !cfg[u].ms) begin
        if (stop_l[u] <= tl) co = 0; else if (stop_e[u] <= th + SD) ce = 1;
      end
      if (co && ce) begin cnt_br++; g = h.dup(); g.on = 0; nh.push_back(g); end
      if (co) h.on = 1; else h.on = 0;
      h.fr = h.on;
      nh.push_back(h);
    end
    // slot mask at the frame boundary
    foreach (nh[i]) begin
      h = nh[i];
      if (!h.fr) begin n2.push_back(h); continue; end
      j0 = h.mi - mkb[u];
      if (j0 < 0) j0 = 0;
      foreach (mk[u][j]) if (j > j0 && mk[u][j].l <= tl) j0 = j;
      foreach (mk[u][j]) if (j >= j0 && (j == j0 || mk[u][j].e <= th)) begin
        g = h.dup(); g.mi = j + mkb[u]; g.mask = mk[u][j].d; n2.push_back(g);
      end
    end
    // words for the frame. A receiver with auto restart decides at the first sample edge of the frame (REQ-FUNC-032)
    hy[u] = n2; rdef = u == 1 && cfg[1].aut && bi[1] == 0 && at_tick;
    if (!rdef) room(u, u == 1 && cfg[1].aut ? stl(tl) : tl, th, te2[u]); else rtl_ = tl;
  endfunction
  bit rdef, at_tick; int rtl_;
  // lower end of the window at a sample edge; the pins of a master receiver are followed SD cycles late
  function int stl(int tl); int x; x = mc - 3 - SD - (cfg[1].ms ? SD + 1 : 0); return x > tl ? x : tl; endfunction
  function void room(int u, int tl, int th, int te);
    Hyp n2[$], n3[$]; Hyp h, g; int need, needl, a, b, nu, tot, n1; bit cs0, cs1; bit over;
    if (ql[u] || dirty[u]) return;
    n2 = hy[u];
    nu = 0; tot = 0;
    foreach (n2[i]) begin
      h = n2[i];
      if (!h.fr) begin n3.push_back(h); tot++; continue; end
      need = wpl(u, h.mask, 1); needl = wpl(u, h.mask, 0); over = need > DEPTH;
      if (h.err) begin
        // the error state of a master begins at the end of a frame; a frame sync that was not started before the error cannot follow
        if (cfg[u].ms && h.errt < tp2[u] - 2 && !z[u]) continue;
        if (!cfg[u].ms) h.fr = 0;
        h.take = 0; n3.push_back(h); tot++; continue;
      end
      tot++;
      if (u == 0) begin a = h.wl(tl) / cfg[0].nl; b = h.we(th) / cfg[0].nl; end
      else begin
        a = DEPTH - occr(h.w.size() + h.pe(tl)) / cfg[1].nl; b = DEPTH - occr(h.w.size() + h.pl(th)) / cfg[1].nl;
        need = wpl(u, h.mask, 1); needl = wpl(u, h.mask, 0);
      end
      if (u == 0) needl = need;
      if (over || (!cfg[u].aut && !cfg[u].ondem)) begin h.take = 1; n3.push_back(h); end
      else if (cfg[u].ondem) begin
        if (b >= needl) begin h.take = 1; h.skip = 0; n3.push_back(h); end
      end else begin
        cs0 = b >= needl; cs1 = a < need;     // may take, may skip
        if (cs0 && cs1) cnt_br++;
        if (cs1) begin
          g = cs0 ? h.dup() : h; if (cs0) tot++;
          if (!g.skip) nu++;
          g.take = 0; g.skip = 1; n3.push_back(g);
        end
        if (cs0) begin h.take = 1; h.skip = 0; n3.push_back(h); end
      end
    end
    if (n3.size() == 0) begin
      if (tol[u]) golost(u);
      else begin
        bad(17, $sformatf("unit=%0d %s", u, cfg[u].ondem ? "on-demand frame started without data or room" : "frame sync in the error state"));
        goql(u);
      end
      return;
    end
    if (cfg[u].ms && !z[u]) n_ok[17]++;
    if (nu > 0) ev(u, u == 0 ? 1 : 4, nu == tot, MSL + SD, te);
    hy[u] = n3; merge(u);
    if (!ql[u]) begin                         // masks that no choice can use any more
      n1 = INF;
      foreach (hy[u][i]) if (hy[u][i].mi < n1) n1 = hy[u][i].mi;
      while (mkb[u] < n1 && mk[u].size() > 1) begin void'(mk[u].pop_front()); mkb[u]++; end
    end
    if (n_on(u) == hy[u].size() && !stop_p[u]) bo_e[u] = INF;
  endfunction
  bit st0arm[2];

  // silence detector at the last sample of a frame
  function void sil_end();
    bit must, may;
    if (cfg[1].nfrm == 0) return;
    if (unsure(1)) funk = 1;
    foreach (hy[1][i]) if (!hy[1][i].fr || hy[1][i].err) funk = 1;      // not certain that the unit receives this frame
    if (!fany) funk = 1;
    if (fnz) begin clo = 0; chi = 0; fired_s = 0; firedm = 0; return; end
    if (funk) begin clo = 0; chi++; fired_s = 0; end else begin clo++; chi++; end
    must = !funk && clo == cfg[1].nfrm && chi == clo && !firedm && !fired_s;
    may = chi >= cfg[1].nfrm && !fired_s;
    if (may) begin ev(1, 8, must, -1); firedm = 1; end
    if (clo >= cfg[1].nfrm) fired_s = 1;
  endfunction

  // may an unfinished reason explain that no frame follows
  function bit gap_ok(int u);
    if (stop_p[u] || z[u] || cfg[u].ondem || ql[u] || dirty[u] || tol[u] || broken) return 1;
    foreach (hy[u][i]) if (hy[u][i].err) return 1;
    return 0;
  endfunction

  // the last bit of a frame is over
  function void frame_end(int u);
    bit all;
    fin[u] = 1;
    all = !ql[u];
    if (cfg[u].early || u == 1) rel_first(u);
    foreach (hy[u][i]) begin
      if (!hy[u][i].fr) all = 0;
      if (!cfg[u].ms && hy[u][i].err) all = 0;     // a slave leaves the frame at the error
      hy[u][i].fr = 0; hy[u][i].half = 0;
    end
    if (ql[u] && cfg[u].ms) all = 1;
    rel_ev(u, 7, all, MSL + SD);
    if (u == 1) rel_ev(1, 8, 1, MSL + SD);
    if (tol[u] && fin[u] && !ns[u]) tol[u] = 0;
    st0arm[u] = 0;
    if (!cfg[u].ms) begin
      fmix = ql[u] ? mixd[u] : n_on(u) != hy[u].size();
      foreach (hy[u][i]) if (stop_p[u] && stop_l[u] <= tp1[u]) hy[u][i].on = 0;
      if (stop_p[u] && stop_l[u] <= tp1[u]) begin fend = 1; eng_off(u); fend = 0; return; end
      if (stop_p[u] && bo_e[u] == INF) bo_e[u] = ac + 1;
    end else if (stop_p[u] && bo_e[u] == INF && !ns[u]) bo_e[u] = back(u) + 1;   // the pins of a master receiver are followed late
    if (!ns[u]) begin
      st[u] = F_ARM; bi[u] = 0;
      if (u == 0 && cfg[0].early) pre[0] = 0;
      if (cfg[u].early) begin
        if (cfg[u].ms && !gap_ok(u)) begin bad(17, $sformatf("unit=%0d no frame sync after the frame", u)); golost(u); end
      end else xpn[u] = 1;
    end
  endfunction

  function bit can_pop(int u);
    if (u == 1 || ql[0] || dirty[0]) return 0;
    foreach (hy[0][i]) if (!hy[0][i].err && hy[0][i].we(mc + 2) >= cfg[0].nl) return 1;
    return 0;
  endfunction
  // places at which a word may leave the transmit FIFO before the slot is seen on the pins
  function void prewin();
    bit w; w = 0;
    case (st[0])
      F_RUN: w = bi[0] < 0 || sb[0] == cfg[0].slotw - 1;
      F_ARM: w = xpn[0] || (cfg[0].ms && !cfg[0].early) || (aed[0] && mc >= load_e[0]) || cfg[0].sh;
      F_WAIT, F_WFALL: w = !cfg[0].early && load_e[0] != INF;
      default: ;
    endcase
    if (w && !pre[0] && can_pop(0)) set_pre();
  endfunction
  // a master receiver has the last sample of a slot one master clock cycle before it is found on the pins (WF-004)
  function void prerx();
    if (st[1] != F_RUN || !cfg[1].ms || pre[1] || ql[1] || dirty[1]) return;
    if (h_ob[1][SD-1] == h_ob[1][SD] || h_ob[1][SD-1] == cfg[1].bpol || bi[1] < 0 || sb[1] != wpos()) return;
    foreach (hy[1][i]) if (hy[1][i].fr && hy[1][i].take && !hy[1][i].err && hy[1][i].mask[sl[1]] && (!cfg[1].pack || hy[1][i].half) && !(cfg[1].mono && hy[1][i].got))
      begin pre[1] = 1; pre_e[1] = ac + WE; end
  endfunction
  function void set_pre();
    if (!pre[0]) begin pre[0] = 1; pre_e[0] = ac + WE; end
  endfunction

  // launch edge of the bit clock: the bit before is over
  function void on_tick(int u);
    int b; bit more;
    if (u == 0 && st[0] == F_RUN && bi[0] >= 0) begin
      for (int k = 0; k < 4; k++) ob[k][31-sb[0]] = h_sdo[1][k];
      oo[31-sb[0]] = h_soe[1];
    end else if (u == 0 && (st[0] == F_ARM || st[0] == F_RUN) && !unsure(0) && n_on(0) == hy[0].size() && idle_ok && !nodata && !(stop_p[0] && !cfg[0].ms) &&
                 !(late[0] && !cfg[0].ms && !cfg[0].early)) begin     // such a slave drives the first bit before it can see that the frame sync is missing (U25)
      // no frame: zeros, line released with the tri-state bit
      begin if (h_sdo[1] == 0 || tol[0]) n_ok[9]++; else bad(9, $sformatf("data=%b without a frame", h_sdo[1])); end
      begin if (h_soe[1] == !(cfg[0].tri_ || cfg[0].lpbk) || tol[0]) n_ok[13]++; else bad(13, $sformatf("o_sdo_oe=%b without a frame, tri=%b", h_soe[1], cfg[0].tri_)); end
    end
    if (st[u] == F_RUN) begin
      if (bi[u] < 0) begin
        at_tick = 1; frame_start(u); at_tick = 0;
        if (st[u] == F_RUN && u == 0) slot_start(0);
      end else begin
        if (u == 0 && sb[0] == cfg[0].slotw - 1) slot_end(sl[0]);
        if (u == 1 && sb[1] == wpos()) rslot_fin();
        if (st[u] != F_RUN) return;
        if (bi[u] == cfg[u].n - 1) begin
          more = ns[u];
          frame_end(u);
          if (more && st[u] == F_RUN) begin
            at_tick = 1; frame_start(u); at_tick = 0;
            if (st[u] == F_RUN && u == 0) slot_start(0);
          end
        end else begin
          bi[u]++; sb[u]++;
          if (sb[u] == cfg[u].slotw) begin
            sb[u] = 0; sl[u]++;
            for (int k = 0; k < 4; k++) if (u == 0) ob[k] = 0;
            if (u == 0) begin oo = 0; slot_start(sl[u]); end
          end
        end
      end
    end
    if (st[u] == F_LOST || st[u] == F_OFF) return;
    if (u == 0) begin
      idle_ok = st[0] != F_OFF;
      // words of the next slot may leave the FIFO in the bit before the slot (WF-003)
    end
    tp2[u] = tp1[u]; tp1[u] = mc; te2[u] = te1[u]; te1[u] = ac;
    ev_first(u);
  endfunction

  // sample edge of the bit clock
  function void on_sample(int u, bit act);
    bit edg, irr, pin, exp_; int k, p; logic [3:0] dv, du;
    pin = !cfg[u].ms;
    // 10.1, ENUM_ST_ARM: only an edge after the load counts; the inactive level before it need not last until a bit clock edge
    edg = act && (!wls[u] || st[u] == F_ARM && pin && ina[u]); wls[u] = act; ina[u] = 0;
    if (edg && st[u] == F_ARM && pin && !srcm(u) && ed_c[u] < tk_c[u] - 2 && tk_c[u] > load_e[u]) begin aed[u] = 0; golost(u); return; end   // edge long before the launch edge (7.1)
    if (edg) fs_t[u] = (pin && !srcm(u)) ? ed_c[u] : mc;
    irr = pin && !srcm(u) && edg && ed_c[u] == mc;
    k = ((srcm(u) || cfg[u].ms) ? 0 : 1);
    if (u == 1) begin
      dv = h_sdi[SD]; du = (h_sdi[SD] ^ h_sdi[SD+1]) | (k ? (h_sdi[SD] ^ h_sdi[SD-1]) : 4'd0);
      if (cfg[1].lpbk) begin
        dv = cfg[0].ms ? h_sdo[SD] : h_sdo[0];
        du = (cfg[1].sh || cfg[0].sh) && cfg[0].lpbk && !lbhid ? ~4'((1 << TX_LINES) - 1) : 4'hF;
        if (lbhid || cfg[0].lpbk == 0) du = 4'hF;
      end
      if (st[1] == F_ARM && edg && !cfg[1].early || st[1] == F_RUN && bi[1] >= 0) begin
        if (st[1] == F_ARM || sb[1] == 0) for (int i = 0; i < 4; i++) begin rb[i] = 0; rbu[i] = 0; end
        p = st[1] == F_ARM ? 31 : 31 - sb[1];
        for (int i = 0; i < 4; i++) begin rb[i][p] = dv[i]; rbu[i][p] = du[i]; end
      end
    end
    if (st[u] == F_ARM && !cfg[u].early) rel_first(u);
    if (st[u] == F_ARM) begin
      if (irr || (aed[u] && !act && pin && !srcm(u) && mc >= load_e[u])) begin
        if (mc >= load_e[u] || irr) begin aed[u] = 0; golost(u); return; end
      end
      aed[u] = 0;
      if (edg && mc < load_e[u]) begin end
      else if (edg) begin
        if (late[u] && !cfg[u].ms) begin golost(u); return; end   // one bit late: not reported for certain (ASM-014)
        st0arm[u] = !xpn[u];
        if (cfg[u].early) begin st[u] = F_RUN; bi[u] = -1; if (fast()) ev_first(u); end
        else begin
          frame_start(u);
          if (st[u] == F_RUN && u == 0) slot_start(0);
        end
        if (cfg[u].ms && !z[u]) begin n_ok[16]++; end
      end else begin
        if (u == 0 && !cfg[0].ms) pre[0] = 0;
        if (xpn[u]) begin
          if (cfg[u].ms) begin
            if (!gap_ok(u)) begin bad(17, $sformatf("unit=%0d no frame sync after the frame", u)); golost(u); return; end
          end else begin miss(u); if (u == 0) und_miss(); end
          if (xpn[u] && !cfg[u].ms && u == 0 && can_pop(0)) begin
            // the slot after the frame may have taken its words before the missing frame sync is seen
            goql(0); last_ac[0][0] = ac; last_mc[0][0] = mc;
          end
          xpn[u] = 0; late[u] = !cfg[u].ms;
        end else if (late[u]) begin
          late[u] = 0;
          rel_ev(u, 5, clean(u) && !srcs(u) && !stop_p[u], MSL + SD); rel_ev(u, u ? 11 : 9, clean(u) && !srcs(u) && !stop_p[u], MSL + SD);
        end
        if (cfg[u].ms) begin if (!act || tol[u]) n_ok[16]++; else bad(16, $sformatf("unit=%0d frame sync active without a frame", u)); end
      end
    end else if (st[u] == F_RUN) begin
      // the decision of this frame is made: a cause that came before it (ev_first) must be there now
      if (u == 1 && rdef) begin rdef = 0; rel_first(1); if (bi[1] == 0) room(1, stl(rtl_), mc + 1, cfg[1].ms ? te2[1] : te1[1]); if (st[1] != F_RUN) return; end
      if (cfg[u].ms && !z[u] && cfg[u].syncw >= 0 && !tol[u]) begin
        // position inside the frame sync
        p = cfg[u].early ? bi[u] + 1 : bi[u];
        if (cfg[u].early && bi[u] == cfg[u].n - 1) begin
          if (act) n_ok[16]++;                  // sync of the next frame
        end else begin if (act == (p < cfg[u].syncw)) n_ok[16]++; else bad(16, $sformatf("unit=%0d bit=%0d frame sync %s", u, bi[u], act ? "active" : "inactive")); end
      end
      exp_ = cfg[u].early && bi[u] == cfg[u].n - 1;
      if (exp_) begin
        if (irr || !act && aed[u] && pin && !srcm(u)) begin aed[u] = 0; golost(u); return; end     // not stable before the sample edge (7.1)
        if (edg) ns[u] = 1;
        else if (!cfg[u].ms) begin miss(u); late[u] = 1; end
      end else if (!cfg[u].ms && (edg || aed[u])) begin
        // a frame sync inside the frame is ignored (REQ-FUNC-022)
        if (bi[u] == cfg[u].n - 1 || (cfg[u].early && bi[u] == cfg[u].n - 2 && irr)) begin golost(u); return; end
        rel_sync(u, edg && !ql[u] && allrun(u) && !stop_p[u] && !srcs(u));
        // a unit that does not take part in this frame starts with this edge
        if (ql[u] ? mixd[u] : n_on(u) != hy[u].size()) begin aed[u] = 0; golost(u); return; end
      end
      aed[u] = 0;
      if (u == 1 && bi[1] >= 0 && sb[1] == wpos()) rslot(sl[1]);
      if (bi[u] == cfg[u].n - 1) begin
        if (u == int'(sh[2][4])) ev(u, 7, 1, -1);
        if (u == 1) sil_end();
      end
    end
  endfunction
  // the frame sync width of the first frame is judged from its second bit on
  function bit clean(int u);        // every choice takes part and none is in the error state
    if (ql[u]) return 0;
    foreach (hy[u][i]) if (!hy[u][i].on || hy[u][i].err) return 0;
    return 1;
  endfunction
  function bit anyerr(int u);
    if (ql[u] && !cfg[u].aut) return 1;
    foreach (hy[u][i]) if (hy[u][i].err) return 1;
    return 0;
  endfunction
  function bit allrun(int u);
    foreach (hy[u][i]) if (!hy[u][i].on || hy[u][i].err || !hy[u][i].fr) return 0;
    return 1;
  endfunction
  // U19 with ASM-014: without automatic restart the first slot after the frame can find no word at the launch edge, before the
  // missing frame sync is seen. The unit is then in the error state, in which no frame sync is checked (10.1, ENUM_ST_ERR).
  function void und_miss();
    Hyp nh[$]; Hyp g; bit k;
    if (cfg[0].aut || cfg[0].ondem || ql[0] || dirty[0]) return;
    foreach (hy[0][i]) begin
      nh.push_back(hy[0][i]);
      k = 0;
      foreach (mk[0][j]) if (j >= hy[0][i].mi - mkb[0] && mk[0][j].d[0]) k = 1;
      if (k && hy[0][i].on && !hy[0][i].err && hy[0][i].wl(tp1[0] - 3) < cfg[0].nl) begin
        cnt_br++; g = hy[0][i].dup(); g.err = 1; g.errt = mc; nh.push_back(g);
      end
    end
    hy[0] = nh; merge(0);
  endfunction
  function void miss(int u);       // frame sync missing at its place: open until the next bit is seen
    if (n_on(u) == 0 && !ql[u]) return;
    ev_sync(u, 1, -1);
  endfunction
  function bit srcm(int u); 
    if (!cfg[u].sh) return 0;
    return st[1-u] == F_OFF ? (sh[bs(1 - u, R_CTRL)][4] && MASTER_EN != 0) : cfg[1-u].ms;
  endfunction
  function int ldl(int u); return opn[u] && !srcm(u) ? INF : load_l[u]; endfunction   // latest load of the configuration (U30)
  function bit srcs(int u); return cfg[u].sh; endfunction

  // ---------------------------------------------------------------- one step of a unit
  function void unit_step(int u);
    int D, o; bit c, p, w, wp, act, oe0, oe1, mst, lp, oew; int s;
    o = 1 - u;
    if (st[u] == F_LOST || st[u] == F_OFF) return;
    mst = cfg[u].ms; s = cfg[u].sh ? o : u; lp = cfg[u].lpbk;
    D = (u == 0 && mst) ? 0 : SD;
    if (mst || srcm(u)) begin
      c = h_ob[s][D]; p = h_ob[s][D+1]; w = h_ow[s][D]; wp = h_ow[s][D+1]; oe0 = h_oboe[s][D] || lp; oe1 = h_oboe[s][D+1] || lp;
      if (!mst && lp) begin          // the enables are low in loopback: the state of the clock master tells the stop
        oe0 = h_act[o][o == 0 ? SD - 1 : 0]; oe1 = h_act[o][o == 0 ? SD : 1];
      end
      if (!mst) begin if (!oe0) c = cfg[u].bpol; if (!oe1) p = cfg[u].bpol; end      // the stopped clock has its idle level
    end else begin
      c = h_ib[s][D]; p = h_ib[s][D+1]; w = h_iw[s][D]; wp = h_iw[s][D+1]; oe0 = 1; oe1 = 1;
    end
    act = w == cfg[u].alv;
    if (act && oe0 && wp != w) la_c[u] = mc;
    // start of a master
    oew = 0; for (int i = 0; i <= SD; i++) if (h_oboe[u][i]) oew = 1;
    if (rs[u]) begin
      // 10.1, ENUM_ST_ARM: after the reset the clock master passes the state ARM again, and this unit sees the inactive level then,
      // whatever the pins show. The bit clock and frame sync until the clock master stops are the end of the old frame.
      hb_e[u] = mc; hb_l[u] = mc; tr_c[u] = mc;
      if (!oe0) begin
        rs[u] = 0; wls[u] = 0; ina[u] = 1; load_e[u] = mc - 1;
        if (!rs2[u]) begin load_l[u] = mc; load_s[u] = -1; end
        if (!lp && la_c[u] > 0 && la_c[u] >= mc - 2) golost(u);   // ASM-028: a frame sync that started just before the clock master stopped
      end else if (!z[u]) golost(u);
      return;
    end
    if (st[u] == F_WFALL && lp) begin
      // The enables are low in loopback. The stop shows as a bit clock phase of a wrong length or as a frame sync change without a launch edge.
      bit sto, res; sto = 0; res = 0;
      if (c != p) begin
        if (mc - rchg[u] < cfg[u].div) sto = 1; else if (mc - rchg[u] > cfg[u].div) res = 1;
        else if (c == cfg[u].bpol) begin rlau[u] = mc; if (rpos[u] > -9) rpos[u] = rpos[u] + 1 >= cfg[u].n ? 0 : rpos[u] + 1; end
        rchg[u] = mc;
      end else if (w != wp) begin if (w) res = 1; else sto = 1; end
      else if (mc - rchg[u] > cfg[u].div) res = 1;
      if (sto || res) begin
        st[u] = F_WAIT; load_e[u] = mc - 1; hb_e[u] = mc;
        // ASM-028: the frame sync was due at the last launch edge before the stop
        if (cfg[o].sh && st[o] == F_ARM && (sto ? mc - rlau[u] <= 2 : 1) && (rpos[u] == -9 || rpos[u] == (cfg[u].early ? cfg[u].n - 1 : 0)) && rlau[u] >= zmc0[u] - 1) golost(o);
      end else if (zst[u] == 2 || !z[u]) begin rlim[u]++; if (rlim[u] > cfg[u].div + 2) begin golost(u); if (cfg[o].sh && st[o] == F_ARM) golost(o); end end
      if (!res) return;
    end
    if (st[u] == F_WFALL) begin
      if (!oe0 && !oew) begin st[u] = F_WAIT; load_e[u] = mc - 1; hb_e[u] = mc; end
      return;
    end
    if (st[u] == F_WAIT) begin
      if (lp ? (c != p || w != wp) : oe0) begin
        if (z[u] && zfl[u] && (ac - zac0[u] <= 3 || mc - zmc0[u] < SD + 8)) begin golost(u); return; end    // started before the soft reset arrived
        if (stop_p[u] && rst_p[u] && mc >= stop_e[u]) begin golost(u); return; end    // start of the first or of the second enable
        if (mc < load_e[u]) bad(17, $sformatf("unit=%0d started without an enable", u));
        else if (load_l[u] != INF) begin if (mc <= load_l[u] + SD + 4 + (lp && lbs[u][1] ? cfg[u].div : 0)) n_ok[17]++; else bad(17, "late start"); end
        if (cfg[0].grp && cfg[1].grp && cfg[0].ms && cfg[1].ms && !lp && load_e[u] != INF && !z[0] && !z[1]) begin
          gs[u] = (gs[o] >= 0 || st[o] == F_WAIT) ? mc - D : -1;
          if (gs[o] >= 0 && gs[u] >= 0) begin begin if (gs[0] == gs[1]) n_ok[18]++; else bad(18, $sformatf("start cycles %0d and %0d", gs[0], gs[1])); end gs[0] = -1; gs[1] = -1; end
        end
        st[u] = F_ARM; tp1[u] = mc; tp2[u] = mc; te1[u] = ac; te2[u] = ac; wls[u] = 0; load_l[u] = mc; load_s[u] = -1; idle_ok = u == 0 ? 0 : idle_ok;
        foreach (hy[u][i]) hy[u][i].on = 1;
        if (fast()) ev_first(u);
        tr_c[u] = mc; tra[u] = 0; hb_e[u] = mc; hb_l[u] = mc;
        if ((cfg[u].crn || lp) && act) begin tol[u] = 1; golost(u); return; end    // ASM-023: no idle level before the first frame
      end else if (stop_p[u] && stop_l[u] != INF && mc > stop_l[u] + SD + 2) eng_off(u);
      else if (!lp && !z[u] && !stop_p[u] && load_l[u] != INF && mc > load_l[u] + SD + 4) begin
        bad(17, $sformatf("unit=%0d does not start", u)); golost(u);
      end
      return;
    end
    if (!mst && (!act || srcm(u) && !oe0)) ina[u] = 1;
    if (cfg[u].sh && srcm(u) && !oe0) begin wls[u] = 0; wap[u] = 0; end
    // the bit clock starts: no word was taken before, the unit was waiting for a frame
    if (cfg[u].sh && srcm(u) && oe0 && !oe1 && st[u] == F_ARM) begin tp1[u] = mc; tp2[u] = mc; te1[u] = ac; te2[u] = ac; end
    // slave: frame sync edges between the bit clock edges
    if (!mst && !srcm(u)) begin
      if (act && wp != w) begin
        ed_c[u] = mc; aed[u] = 1;
        ev_first(u);
        // a frame sync at a wrong place: reported from the edge on, decided at the next sample edge
        if (st[u] == F_RUN && !(cfg[u].early && bi[u] == cfg[u].n - 1 && tk_c[u] >= sm_c[u]) || st[u] == F_ARM && late[u]) ev_sync(u, 1, -1);
      end
    end
    // hung timer
    if (c != p && oe0 && oe1 || w != wp && act) begin hb_e[u] = mc; end
    if (c != p || w != wp) begin
      hb_l[u] = mc;
      if (hcr[u]) begin hcr[u] = 0; rel_ev(u, 6, 0, MSL + SD); rel_ev(u, u ? 12 : 10, 0, MSL + SD); end
      hdn[u] = 0;
    end
    if (cfg[u].tmo > 0 && load_e[u] != INF) begin
      int be, bl;
      be = hb_e[u] > load_e[u] ? hb_e[u] : load_e[u]; bl = hb_l[u] > ldl(u) && ldl(u) != INF ? hb_l[u] : ldl(u);
      if (!hcr[u] && !hdn[u] && mc >= be + 256 * cfg[u].tmo - 3) begin hcr[u] = 1; ev_hung(u, 1, -1); end
      if (hcr[u] && bl != INF && mc >= bl + 256 * cfg[u].tmo + 4) begin
        bit k; k = n_on(u) == hy[u].size() || (st[u] == F_ARM && !stop_p[u]);
        foreach (hy[u][i]) if (hy[u][i].err) k = 0;
        hcr[u] = 0; hdn[u] = 1; rel_ev(u, 6, k && !stop_p[u] && !ql[u], 0); rel_ev(u, u ? 12 : 10, k && !stop_p[u] && !ql[u], 0);
      end
    end
    // stop of a unit without a frame
    if (st[u] == F_ARM && stop_p[u]) begin
      if (bo_e[u] == INF && mc >= stop_e[u]) bo_e[u] = back(u) + 1;
      // the place of the next frame sync is not reached yet: the unit may stay until the next sample edge
      if (!mst && xpn[u] && !srcm(u) && stop_l[u] != INF && mc > stop_l[u] + 3) begin if (rst_p[u]) begin golost(u); return; end end
      else
      if (mst && !lp) begin
        if (!oe0) begin n_ok[17]++; eng_off(u); return; end
        if (stop_l[u] != INF && mc > stop_l[u] + 4 * cfg[u].div + 8 && mc > off_t[u] + 4 * cfg[u].div + 8) begin
          bad(17, $sformatf("unit=%0d does not stop", u)); golost(u); return;
        end
      end else if (mst && rst_p[u] && stop_l[u] != INF && mc > stop_l[u] + 3) begin golost(u); return; end   // loopback: a short stop is not seen
      else if (stop_l[u] != INF && mc > stop_l[u] + 3 && (!mst || mc > off_t[u] + 3)) begin eng_off(u); return; end
    end
    if (mst && !lp && !oe0) begin
      if (z[u] && zfl[u]) begin st[u] = F_WAIT; hb_e[u] = mc; end
      else if (st[u] == F_RUN && bi[u] == cfg[u].n - 1 && stop_p[u] && !ns[u]) begin off_t[u] = mc; on_tick(u); if (st[u] == F_ARM) eng_off(u); end
      else begin bad(17, $sformatf("unit=%0d bit clock enable low in a frame", u)); golost(u); end
      return;
    end
    // in loopback the stop at the end of a frame shows no launch edge
    if (mst && lp && st[u] == F_RUN && bi[u] == cfg[u].n - 1 && stop_p[u] && !ns[u] && c == p && mc - tr_c[u] >= cfg[u].div && c != cfg[u].bpol) begin
      off_t[u] = mc; on_tick(u); if (st[u] == F_ARM) eng_off(u); return;
    end
    if (c != p && (!mst || oe0 && oe1)) begin
      // phase length
      if (mst && st[u] == F_RUN && bi[u] >= 0 && !z[u] && tra[u] != 0 && !(start_c[u] >= tr_c[u] - 2 && tol[u]))
        begin if (mc - tr_c[u] == cfg[u].div) n_ok[15]++; else bad(15, $sformatf("unit=%0d half period=%0d expected=%0d", u, mc - tr_c[u], cfg[u].div)); end
      if (!mst && !srcm(u) && mc - tr_c[u] < 2 && tra[u] != 0) begin golost(u); return; end
      tr_c[u] = mc; tra[u] = 1;
      if (c == cfg[u].bpol) begin
        // a frame sync edge between the sample edge and the next launch edge
        if (!mst && !srcm(u) && aed[u] && ed_c[u] > sm_c[u] && ed_c[u] < mc - 1 && st[u] == F_RUN) begin
          if (bi[u] >= cfg[u].n - 2) begin golost(u); return; end
        end
        tk_c[u] = mc; off_t[u] = mc;
        on_tick(u);
      end else begin
        sm_c[u] = mc;
        // in loopback the enables do not show the stop: the return of the pins to low is no bit clock edge
        if (lp && (mst || srcm(u)) && st[u] == F_ARM && stop_p[mst ? u : o]) begin
          if (stop_l[mst ? u : o] <= tp1[u]) return;
          if (act && !wls[u]) begin golost(u); return; end
        end
        if (mst && st[u] == F_RUN && !z[u] && !tol[u] && (w != wp || (u == 0 && h_sdo[0] != h_sdo[1])))
          bad(15, $sformatf("unit=%0d frame sync or data changed at the sample edge", u));
        on_sample(u, act);
      end
    end else if (mst && st[u] == F_RUN && bi[u] >= 0 && !z[u] && !tol[u]) begin
      if (w != wp || (u == 0 && h_sdo[0] != h_sdo[1]))
        bad(15, $sformatf("unit=%0d frame sync or data changed without a launch edge", u));
    end
  endfunction
  int gs[2], off_t[2], fs_t[2];

  function string dump(int u);
    string t; t = $sformatf("pre=%b stp=%b tol=%b lt=%b xp=%b mk=%0d", pre[u], stop_p[u], tol[u], late[u], xpn[u], mkb[u] + mk[u].size());
    foreach (hy[u][i]) if (i < 6) begin t = {t, $sformatf(" {%s%s%s%s%s%s m%0d w%0d p%0d}", hy[u][i].on ? "O" : "-", hy[u][i].fr ? "F" : "-", hy[u][i].take ? "T" : "-", hy[u][i].err ? "E" : "-", hy[u][i].skip ? "S" : "-", hy[u][i].half ? "H" : "-", hy[u][i].mi, hy[u][i].w.size(), hy[u][i].p.size())};
      if (dbg) foreach (hy[u][i].w[j]) if (j < 5) t = {t, $sformatf("%h,", hy[u][i].w[j].d[7:0])}; end
    return t;
  endfunction
  function void quiet(int u);   // outputs of a unit that is stopped, a slave or not built
    logic [5:0] v; bit off, sla;
    v = u == 0 ? {o_bclk_tx, o_bclk_tx_oe, o_ws_tx, o_ws_tx_oe, |o_sdo, o_sdo_oe} : {o_bclk_rx, o_bclk_rx_oe, o_ws_rx, o_ws_rx_oe, 2'b00};
    if (!built(u)) begin begin if (v == 0) n_ok[14]++; else bad(14, $sformatf("absent unit=%0d outputs=%b", u, v)); end return; end
    if (u == 0) for (int k = TX_LINES; k < 4; k++) if (o_sdo[k] !== 1'b0) bad(14, "data of a line that is not built");
    if (broken || z[u]) return;
    off = st[u] == F_OFF && mc > off_c[u] + SD + 6;
    // 10.1 ENUM_ST_OFF, ASM-030: the level of the last configuration; a slave takes the pin low when it has loaded its configuration
    if (off) begin if (v[5] && lbs[u][1]) v[5] = 0; else if (!v[5] && !lbs[u][0]) v[5] = 1; end
    else if (lbs[u][1] && !(load_l[u] != INF && mc > load_l[u] + 2)) v[5] = 0;
    sla = MASTER_EN == 0 || (st[u] != F_LOST && st[u] != F_OFF && !cfg[u].ms && !cfg[u].sh && !(sh[bs(u, R_CTRL)][4]) && mc > off_c[u] + SD + 6);
    if (off) begin if (v == 0) n_ok[14]++; else bad(14, $sformatf("stopped unit=%0d outputs {bclk xor expected,oe,ws,oe,sdo,oe}=%b", u, v)); end
    else if (sla) begin if (v[5:2] == 0) n_ok[14]++; else bad(14, $sformatf("slave unit=%0d outputs {bclk,oe,ws,oe}=%b", u, v[5:2])); end
    if (st[u] == F_ARM || st[u] == F_RUN) begin
      if (cfg[u].ms) begin if (v[4] == !cfg[u].lpbk && v[2] == !cfg[u].lpbk || (st[u] == F_ARM) || u == 1) n_ok[13]++; else bad(13, $sformatf("unit=%0d clock enables=%b%b", u, v[4], v[2])); end
      if (cfg[u].lpbk && n_on(u) == hy[u].size() && !ql[u]) begin if (!v[4] && !v[2] && !v[0]) n_ok[13]++; else bad(13, $sformatf("unit=%0d enables in loopback", u)); end
    end
  endfunction

  function void mclk_step();
    mc++;
    for (int i = 7; i > 0; i--) ac_h[i] = ac_h[i-1];
    ac_h[0] = ac;
    for (int i = HL - 1; i > 0; i--) begin h_sdo[i] = h_sdo[i-1]; h_sdi[i] = h_sdi[i-1]; end
    h_sdo[0] = o_sdo; h_sdi[0] = i_sdi; h_soe = {h_soe[HL-2:0], o_sdo_oe};
    h_ob[0] = {h_ob[0][HL-2:0], o_bclk_tx}; h_ob[1] = {h_ob[1][HL-2:0], o_bclk_rx};
    h_ow[0] = {h_ow[0][HL-2:0], o_ws_tx}; h_ow[1] = {h_ow[1][HL-2:0], o_ws_rx};
    h_oboe[0] = {h_oboe[0][HL-2:0], o_bclk_tx_oe}; h_oboe[1] = {h_oboe[1][HL-2:0], o_bclk_rx_oe};
    h_owoe[0] = {h_owoe[0][HL-2:0], o_ws_tx_oe}; h_owoe[1] = {h_owoe[1][HL-2:0], o_ws_rx_oe};
    h_ib[0] = {h_ib[0][HL-2:0], i_bclk_tx}; h_ib[1] = {h_ib[1][HL-2:0], i_bclk_rx};
    h_iw[0] = {h_iw[0][HL-2:0], i_ws_tx}; h_iw[1] = {h_iw[1][HL-2:0], i_ws_rx};
    if (i_rst_n_mclk === 1'b1) rf_m = -1;
    if (i_rst_n_mclk !== 1'b1 || mrel < 2) begin
      if (i_rst_n_mclk === 1'b1) mrel++; else mrel = 0;
      if (i_rst_n_mclk === 1'b1 || rf_m >= 0 && $realtime > rf_m) begin if ({o_bclk_tx, o_bclk_tx_oe, o_ws_tx, o_ws_tx_oe, o_sdo, o_sdo_oe, o_bclk_rx, o_bclk_rx_oe, o_ws_rx, o_ws_rx_oe} === 13'd0) n_ok[14]++; else bad(14,
            "serial outputs in reset"); end
    end else begin
      // latest times that start in this domain
      for (int b = 0; b < NB; b++) for (int i = 0; i < evq[b].size(); i++) begin
        if (evq[b][i].s > 0) evq[b][i].s--;
        if (evq[b][i].s == 0 && evq[b][i].l == INF) evq[b][i].l = ac + EVL;
      end
      for (int i = 0; i < hy[0].size(); i++) for (int k = 0; k < hy[0][i].p.size(); k++) if (hy[0][i].p[k].s > 0) begin
        hy[0][i].p[k].s--; if (hy[0][i].p[k].s == 0) hy[0][i].p[k].l = ac + WLA;
      end
      for (int i = 0; i < hy[1].size(); i++) for (int j = hy[1][i].w.size() - 1; j >= 0 && (hy[1][i].w[j].s != 0); j--) if (hy[1][i].w[j].s > 0) begin
        hy[1][i].w[j].s--; if (hy[1][i].w[j].s == 0) hy[1][i].w[j].l = ac + WLA;
      end
      for (int u = 0; u < 2; u++) begin
        if (bo_s[u] > 0) begin bo_s[u]--; if (bo_s[u] == 0) begin bo_l[u] = ac + SD + 4; bo_s[u] = -1; end end
        if (z[u] && zst[u] == 1) begin zcnt[u]--; if (zcnt[u] == 0) begin zst[u] = 2; zcnt[u] = Z2A; end end
        if (built(u)) unit_step(u);
        if (u == 0 && built(0)) prewin();
        if (u == 1 && built(1)) prerx();
        if (z[u]) zsl[u] = 1;
        quiet(u);
      end
      for (int u = 0; u < 2; u++) h_act[u] = {h_act[u][HL-2:0], st[u] == F_ARM || st[u] == F_RUN || st[u] == F_LOST};
    end
  endfunction
  endclass
endpackage

module i2s_reg_model
  import i2s_model_pkg::*;
#(
  parameter int TX_EN = 1, RX_EN = 1, TX_LINES = 1, RX_LINES = 1, DEPTH = 16, MAX_SLOTS = 32, FMT_EXT_EN = 1, PACK_EN = 1,
  parameter int MASTER_EN = 1, ONDEM_EN = 1, TRI_EN = 1, HUNG_EN = 1, DMA_EN = 1, LINE_EN = 1, AUD_EN = 1, LPBK_EN = 1,
  parameter int SYNC_DEPTH = 2
) (
  input logic i_clk_apb, i_rst_n_apb, i_clk_mclk, i_rst_n_mclk,
  input logic i_apb_psel, i_apb_penable, i_apb_pwrite,
  input logic [15:0] i_apb_paddr,
  input logic [31:0] i_apb_pwdata,
  input logic [3:0] i_apb_pstrb,
  input logic [2:0] i_apb_pprot,
  input logic o_apb_pready, o_apb_pslverr,
  input logic [31:0] o_apb_prdata,
  input logic i_protect_en, i_slverr_en,
  input logic o_bclk_tx, o_bclk_tx_oe, i_bclk_tx, o_ws_tx, o_ws_tx_oe, i_ws_tx,
  input logic [3:0] o_sdo,
  input logic o_sdo_oe,
  input logic o_bclk_rx, o_bclk_rx_oe, i_bclk_rx, o_ws_rx, o_ws_rx_oe, i_ws_rx,
  input logic [3:0] i_sdi,
  input logic o_int_i2s, o_int_i2s_tx, o_int_i2s_rx,
  output int tx_lvl_lo, tx_lvl_hi, rx_lvl_lo, rx_lvl_hi,
  output int tx_cap, rx_cap, tx_wm, rx_wm,
  output logic tx_dma_en, rx_dma_en, tx_lvl_known, rx_lvl_known
);
  localparam int NCHK = reg_core::NCHK;
  string nm[1:NCHK];
  int n_ok[1:NCHK], n_bad[1:NCHK], n_open[1:NCHK];   // decided and right, wrong, either value accepted
  int cnt_ql, cnt_lost, cnt_br;                      // fallbacks: content not known, position not known, branches
  function automatic int total_bad();
    int s; s = 0;
    foreach (n_bad[i]) s += n_bad[i];
    return s;
  endfunction
  reg_core core;
  initial begin
    core = new(TX_EN, RX_EN, TX_LINES, RX_LINES, DEPTH, MAX_SLOTS, FMT_EXT_EN, PACK_EN, MASTER_EN, ONDEM_EN, TRI_EN, HUNG_EN, DMA_EN, LINE_EN, AUD_EN, LPBK_EN, SYNC_DEPTH);
    for (int i = 1; i <= NCHK; i++) nm[i] = core.nm[i];
    copy();
  end
  function automatic void copy();
    for (int i = 1; i <= NCHK; i++) begin n_ok[i] = core.n_ok[i]; n_bad[i] = core.n_bad[i]; n_open[i] = core.n_open[i]; end
    cnt_ql = core.cnt_ql; cnt_lost = core.cnt_lost; cnt_br = core.cnt_br;
  endfunction
  // the levels change on the APB side only at an APB edge, so they are published there for the next edge
  task automatic outputs();
    tx_lvl_lo <= core.pub_lo[0]; tx_lvl_hi <= core.pub_hi[0]; rx_lvl_lo <= core.pub_lo[1]; rx_lvl_hi <= core.pub_hi[1];
    tx_cap <= core.cap(0); rx_cap <= core.cap(1); tx_wm <= core.wm(0); rx_wm <= core.wm(1);
    tx_dma_en <= core.dma_on(0); rx_dma_en <= core.dma_on(1);
    tx_lvl_known <= core.lvl_ok(0); rx_lvl_known <= core.lvl_ok(1);
  endtask
  always @(negedge i_rst_n_apb) begin core.i_rst_n_apb = i_rst_n_apb; core.i_rst_n_mclk = i_rst_n_mclk; core.rst_apb(); outputs(); end
  always @(negedge i_rst_n_mclk) begin core.i_rst_n_apb = i_rst_n_apb; core.i_rst_n_mclk = i_rst_n_mclk; core.rst_mclk(); end
  always @(posedge i_clk_apb) begin
    core.i_rst_n_apb = i_rst_n_apb;
    core.i_apb_psel = i_apb_psel;
    core.i_apb_penable = i_apb_penable;
    core.i_apb_pwrite = i_apb_pwrite;
    core.i_apb_paddr = i_apb_paddr;
    core.i_apb_pwdata = i_apb_pwdata;
    core.i_apb_pstrb = i_apb_pstrb;
    core.i_apb_pprot = i_apb_pprot;
    core.o_apb_pready = o_apb_pready;
    core.o_apb_pslverr = o_apb_pslverr;
    core.o_apb_prdata = o_apb_prdata;
    core.i_protect_en = i_protect_en;
    core.i_slverr_en = i_slverr_en;
    core.o_int_i2s = o_int_i2s;
    core.o_int_i2s_tx = o_int_i2s_tx;
    core.o_int_i2s_rx = o_int_i2s_rx;
    core.apb_step(); outputs(); copy();
  end
  always @(posedge i_clk_mclk) begin
    core.i_rst_n_mclk = i_rst_n_mclk;
    core.o_bclk_tx = o_bclk_tx;
    core.o_bclk_tx_oe = o_bclk_tx_oe;
    core.i_bclk_tx = i_bclk_tx;
    core.o_ws_tx = o_ws_tx;
    core.o_ws_tx_oe = o_ws_tx_oe;
    core.i_ws_tx = i_ws_tx;
    core.o_sdo = o_sdo;
    core.o_sdo_oe = o_sdo_oe;
    core.o_bclk_rx = o_bclk_rx;
    core.o_bclk_rx_oe = o_bclk_rx_oe;
    core.i_bclk_rx = i_bclk_rx;
    core.o_ws_rx = o_ws_rx;
    core.o_ws_rx_oe = o_ws_rx_oe;
    core.i_ws_rx = i_ws_rx;
    core.i_sdi = i_sdi;
    core.i_rst_n_mclk = i_rst_n_mclk; core.mclk_step(); copy();
  end
endmodule
