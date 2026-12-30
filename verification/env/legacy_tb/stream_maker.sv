// Stream maker of the qualification bench. It produces pin streams that follow spec.md (same reader as the models, so it is
// no independent proof of the IP). Its crossing latencies are variables, so that both ends of a window can be produced.
`timescale 1ns/1ps
package stream_maker_pkg;
  class maker;
  `include "i2s_reg_tab.svh"
  int TX_EN, RX_EN, TX_LINES, RX_LINES, DEPTH, MAX_SLOTS, FMT_EXT_EN, PACK_EN, MASTER_EN, ONDEM_EN, TRI_EN, HUNG_EN, DMA_EN, LINE_EN, AUD_EN, LPBK_EN, SYNC_DEPTH;
  logic i_clk_apb;
  logic i_rst_n_apb;
  logic i_clk_mclk;
  logic i_rst_n_mclk;
  logic i_apb_psel;
  logic i_apb_penable;
  logic i_apb_pwrite;
  logic [15:0] i_apb_paddr;
  logic [31:0] i_apb_pwdata;
  logic [3:0] i_apb_pstrb;
  logic [2:0] i_apb_pprot;
  logic o_apb_pready;
  logic o_apb_pslverr;
  logic [31:0] o_apb_prdata;
  logic i_protect_en;
  logic i_slverr_en;
  logic o_bclk_tx;
  logic o_bclk_tx_oe;
  logic i_bclk_tx;
  logic o_ws_tx;
  logic o_ws_tx_oe;
  logic i_ws_tx;
  logic [3:0] o_sdo;
  logic o_sdo_oe;
  logic o_bclk_rx;
  logic o_bclk_rx_oe;
  logic i_bclk_rx;
  logic o_ws_rx;
  logic o_ws_rx_oe;
  logic i_ws_rx;
  logic [3:0] i_sdi;
  logic o_int_i2s;
  logic o_int_i2s_tx;
  logic o_int_i2s_rx;
  logic o_dma_tx_req;
  logic o_dma_tx_single;
  logic o_dma_rx_req;
  logic o_dma_rx_single;
  logic i_dma_tx_ack;
  logic i_dma_rx_ack;
  function new(int tx_en_, int rx_en_, int tx_lines_, int rx_lines_, int depth_, int max_slots_, int fmt_ext_en_, int pack_en_, int master_en_, int ondem_en_, int tri_en_, int hung_en_, int dma_en_, int line_en_, int aud_en_, int lpbk_en_, int sync_depth_);
    TX_EN = tx_en_;    RX_EN = rx_en_;    TX_LINES = tx_lines_;    RX_LINES = rx_lines_;    DEPTH = depth_;    MAX_SLOTS = max_slots_;    FMT_EXT_EN = fmt_ext_en_;    PACK_EN = pack_en_;    MASTER_EN = master_en_;    ONDEM_EN = ondem_en_;    TRI_EN = tri_en_;    HUNG_EN = hung_en_;    DMA_EN = dma_en_;    LINE_EN = line_en_;    AUD_EN = aud_en_;    LPBK_EN = lpbk_en_;    SYNC_DEPTH = sync_depth_;
    SD = SYNC_DEPTH; arst(); mrst();
  endfunction
  int SD;
  // latency variables (number of flops), set by the bench
  int k_lvl = 3, k_ev = 2, k_snap = 3, k_mask = 4, k_fl = 3, k_jit = 1;
  int k_nostop = 0, k_gap = 0, k_und2 = 0, k_early = 0;     // wrong streams that need a wrong frame
  typedef struct packed { bit ms, sh, ondem, aut, tri_, mono, mute, sext, padz, grp, lpbk, early, alv, bpol, align, pack;
    int syncw, n, nslot, slotw, dataw, div, nl, tmo, nfrm; logic [3:0] lm; } c_t;
  logic [31:0] sh[256];
  function int bs(int u, int o); return (u == 0 ? 64 : 128) + o; endfunction
  function int lines(int u); return u == 0 ? TX_LINES : RX_LINES; endfunction
  function bit built(int u); return u == 0 ? TX_EN != 0 : RX_EN != 0; endfunction
  function logic [3:0] lmk(int u); logic [3:0] b; b = 4'((1 << lines(u)) - 1); return LINE_EN != 0 ? sh[bs(u,9)][3:0] & b : b; endfunction
  function int cap(int u); return DEPTH * $countones(lmk(u)); endfunction
  function c_t snap(int u);
    c_t c; logic [31:0] k, f, s; int fmt; bit bt; bt = TX_EN != 0 && RX_EN != 0;
    k = sh[bs(u,0)]; f = sh[bs(u,1)]; s = sh[bs(u,2)];
    c.sh = k[5] && bt && !(u == 0 && sh[bs(1,0)][5]); c.ms = k[4] && MASTER_EN != 0 && !c.sh; c.ondem = k[6] && c.ms && ONDEM_EN != 0; c.aut = k[7];
    c.tri_ = k[8] && TRI_EN != 0; c.mono = k[10] && AUD_EN != 0; c.mute = 0; c.sext = k[11] && AUD_EN != 0; c.padz = k[12] && c.tri_;
    c.grp = k[13] && bt; c.lpbk = sh[2][8] && bt && LPBK_EN != 0;
    fmt = FMT_EXT_EN != 0 ? int'(f[2:0]) : 1; if (fmt > 5) fmt = 1;
    c.align = f[3]; c.pack = f[4] && PACK_EN != 0 && !c.mono; c.nslot = int'(f[13:8]); c.slotw = int'(f[21:16]); c.dataw = int'(f[29:24]); c.n = c.nslot * c.slotw;
    c.early = fmt == 1 || fmt == 3 || fmt == 5 || fmt == 0 && s[9]; c.alv = !(fmt == 1 || fmt == 2 || fmt == 0 && s[8]);
    c.syncw = fmt == 0 ? int'(s[5:0]) : fmt < 3 ? c.n / 2 : fmt == 4 ? c.slotw : 1;
    c.bpol = s[12]; c.div = int'(sh[bs(u,3)][15:0]); c.lm = lmk(u); c.nl = $countones(c.lm);
    c.tmo = HUNG_EN != 0 ? int'(sh[bs(u,8)][15:0]) : 0; c.nfrm = AUD_EN != 0 ? int'(sh[bs(u,10)][15:0]) : 0;
    return c;
  endfunction
  // counts and crossings
  logic [31:0] mem[2][4096];
  int wc[2], rc[2];                 // words written and read
  int a2m[2][32], m2a[2][64]; int ap = 0, mp = 0;       // tx: wc to mclk, rc to apb; rx: rc to mclk, wc to apb
  int evc[2][6], evp[2][6][64];     // 0 und/ovr 1 sync 2 hung 3 frm 4 sil
  bit fl_p[2], fl_sr[2]; int fl_c[2]; int fl_m[2]; int fl_b[2];
  int enp[2], stopc[2], stopp[2][8]; logic [31:0] mkp[2][32]; bit mup[8]; bit bsy[2][8];
  logic [8:0] raw, inj_d; logic [1:0] fsy, fhu;
  logic pq; logic [31:0] pd;
  function int lvl(int u);
    return u == 0 ? wc[0] - m2a[0][(ap - SD - k_lvl) & 63] : m2a[1][(ap - SD - k_lvl) & 63] - rc[1];
  endfunction
  function bit busy(int u); return built(u) && (sh[bs(u,0)][0] || fl_p[u] || bsy[u][SD-1]); endfunction
  function void mreset(int u);
    wc[u] = 0; rc[u] = 0; for (int i = 0; i < 32; i++) a2m[u][i] = 0; for (int i = 0; i < 64; i++) m2a[u][i] = 0;
  endfunction
  typedef enum int {OFF, ARM, RUN, ERR} s_t;
  s_t st[2]; c_t cf[2]; int pos[2], wsc[2], cnt[2]; bit nxt[2], stp[2], take[2], errp[2], skp[2], needw[2], ews[2];
  logic [31:0] mke[2]; bit mue, half[2], got[2]; logic [31:0] cw[2][4]; logic [31:0] shf[4]; bit zslot; int resv;
  logic bck[2], wsk[2], oek[2];
  logic [7:0] pb[2], pw[2]; logic pwd[2]; logic [3:0] psd[8], pso[8]; logic [7:0] ob[2], ow[2], oo[2];
  // one extra cycle for a changed value now and then, never two in a row for the same change (synchroniser settling)
  bit jd[24];
  function bit jit(int i, bit chg);
    if (k_jit == 0 || !chg || jd[i]) begin jd[i] = 0; return 0; end
    jd[i] = $urandom_range(2) == 0; return jd[i];
  endfunction
  int hc[2]; bit hd[2]; int silc; bit silf, fz;
  typedef struct packed { bit v, last, flast, first, m, tk; int slot, b; } rx_t;
  rx_t rp[8]; logic [31:0] ra[4]; bit rtake, rerr; bit rq_v; logic [31:0] rmask;
  int snp[2];

  function void arst();
    for (int i = 0; i < 256; i++) sh[i] = 0;
    for (int a = 0; a < 'h400; a += 4) if (tab_known(16'(a))) sh[a>>2] = tab_reset(16'(a)) & tab_rw(16'(a));
    raw = 0; inj_d = 0; fsy = 0; fhu = 0; pq = 0; o_apb_pready = 0; o_apb_pslverr = 0; o_apb_prdata = 0;
    o_int_i2s = 0; o_int_i2s_tx = 0; o_int_i2s_rx = 0; o_dma_tx_req = 0; o_dma_rx_req = 0; o_dma_tx_single = 0; o_dma_rx_single = 0; ds[0] = 0; ds[1] = 0;
    for (int u = 0; u < 2; u++) begin mreset(u); fl_p[u] = 0; stopc[u] = 0; for (int e = 0; e < 6; e++) begin evc[u][e] = 0; for (int i = 0; i < 64; i++) evp[u][e][i] = 0; end
      for (int i = 0; i < 32; i++) mkp[u][i] = '1; for (int i = 0; i < 8; i++) begin stopp[u][i] = 0; bsy[u][i] = 0; end enp[u] = 0; fl_c[u] = 0; fl_m[u] = 0; fl_b[u] = 0; end
    for (int i = 0; i < 8; i++) mup[i] = 0;
  endfunction
  function void mrst();
    for (int u = 0; u < 2; u++) begin off(u); bck[u] = 0; pb[u] = 0; pw[u] = 0; ob[u] = 0; ow[u] = 0; oo[u] = 0; pwd[u] = 0; skp[u] = 0; snp[u] = 0; mke[u] = '1; hd[u] = 0; hc[u] = 0; end
    for (int i = 0; i < 8; i++) begin rp[i] = 0; psd[i] = 0; pso[i] = 0; end
    o_sdo = 0; o_sdo_oe = 0; mue = 0; resv = 0;
  endfunction
  function void off(int u);
    s_t was; was = st[u];
    st[u] = OFF; pos[u] = 0; wsc[u] = 0; cnt[u] = 0; nxt[u] = 0; stp[u] = 0; take[u] = 0; errp[u] = 0; needw[u] = 0; skp[u] = 0; snp[u] = 0;
    if (was != OFF) bck[u] = cf[u].ms && cf[u].bpol;        // the level of the last configuration stays (ASM-030)
    wsk[u] = 0; oek[u] = 0; if (u == 0) begin half[0] = 0; got[0] = 0; end else begin rerr = 0; rtake = 0; resv = 0; dfr = 0; end
  endfunction
  int ds[2];
  int arl = 0, mrl = 0;

  function logic [31:0] rdv(logic [15:0] a);
    int i, u; logic [31:0] v; i = int'(a[9:2]); u = i >= 128 ? 1 : 0; v = sh[i];
    if (a[1:0] != 0 || !tab_known(a)) return 0;
    case (i)
      0: v = tab_reset(0);
      1: begin v = 0; v[0] = TX_EN != 0; v[1] = RX_EN != 0; v[6:4] = TX_EN != 0 ? 3'(TX_LINES) : 0; v[10:8] = RX_EN != 0 ? 3'(RX_LINES) : 0; v[15:12] = 4'($clog2(DEPTH)); v[21:16] = 6'(MAX_SLOTS);
           v[24] = PACK_EN != 0; v[25] = MASTER_EN != 0; v[26] = ONDEM_EN != 0; v[27] = TRI_EN != 0; v[28] = HUNG_EN != 0; v[29] = DMA_EN != 0; v[30] = FMT_EXT_EN != 0; end
      3: begin v = 0; v[0] = busy(0); v[1] = busy(1); v[4] = |(raw & sh[5][8:0]); end
      4: v = 32'(raw);
      7: v = 32'(raw & sh[5][8:0]);
      8: v = {29'd0, LPBK_EN != 0, AUD_EN != 0, LINE_EN != 0};
      70, 134: begin v = 0; if (built(u)) begin v[0] = busy(u); v[1] = lvl(u) == 0; v[2] = lvl(u) == cap(u); v[4] = fsy[u]; v[5] = fhu[u]; v[27:16] = 12'(lvl(u)); end end
      71: v = 0;
      135: if (RX_EN != 0 && lvl(1) > 0) begin v = mem[1][rc[1] % 4096]; rc[1]++; end else v = 0;
      default: ;
    endcase
    return v;
  endfunction
  function void flr(int u, bit s); if (built(u)) begin fl_sr[u] = s | (fl_p[u] & fl_sr[u]); if (!fl_p[u]) begin fl_c[u]++; fl_p[u] = 1; end else if (fl_m[u] == fl_c[u]) begin fl_c[u]++; fl_b[u] = 0; end end endfunction
  function void apb();
    logic [8:0] set, clr; logic [31:0] n, o; int i, u; bit err; logic [8:0] m; logic pqn; logic [31:0] pdn; bit c, a; logic [31:0] wd; int kk;
    set = 0; clr = 0; pqn = 0; pdn = 0;
    if (TX_EN != 0 && lvl(0) <= int'(sh[bs(0,5)][11:0])) set[0] = 1;
    if (RX_EN != 0 && lvl(1) >= int'(sh[bs(1,5)][11:0])) set[3] = 1;
    set |= sh[6][8:0] & ~inj_d; inj_d = sh[6][8:0];
    m = raw & sh[5][8:0];
    o_int_i2s = |m; o_int_i2s_tx = |(m & 9'h0E7); o_int_i2s_rx = |(m & 9'h1F8);
    for (int d = 0; d < 2; d++) if (DMA_EN != 0 && built(d)) begin
      c = d == 0 ? lvl(0) <= int'(sh[bs(0,5)][11:0]) : lvl(1) >= int'(sh[bs(1,5)][11:0]); a = d == 0 ? i_dma_tx_ack : i_dma_rx_ack;
      case (ds[d]) 0: if (c && !a && sh[bs(d,0)][9]) ds[d] = 1; 1: if (a) ds[d] = 2; else if (!sh[bs(d,0)][9]) ds[d] = 0; default: if (!a) ds[d] = 0; endcase
      if (d == 0) begin o_dma_tx_req = ds[0] == 1; o_dma_tx_single = !a && lvl(0) < cap(0); end
      else begin o_dma_rx_req = ds[1] == 1; o_dma_rx_single = !a && lvl(1) > 0; end
    end
    if (pq) begin
      if (fl_p[0]) begin end else if (lvl(0) >= cap(0)) set[2] = 1; else begin mem[0][wc[0] % 4096] = pd; wc[0]++; end
    end
    // register access
    err = i_slverr_en && ((i_apb_pwrite && i_apb_pstrb != 15) || i_apb_paddr[1:0] != 0 || (i_protect_en && i_apb_pprot[1]));
    if (i_apb_psel && !i_apb_penable) begin o_apb_pready = err; o_apb_pslverr = err; end
    else if (i_apb_psel && !o_apb_pready) begin
      o_apb_pready = 1; i = int'(i_apb_paddr[9:2]); u = i >= 128 ? 1 : 0;
      if (!i_apb_pwrite) o_apb_prdata = rdv(i_apb_paddr);
      else if (i_apb_paddr[1:0] == 0 && tab_known(i_apb_paddr)) begin
        o = sh[i]; n = o; wd = 0;
        for (int b = 0; b < 4; b++) if (i_apb_pstrb[b]) begin n[8*b+:8] = i_apb_pwdata[8*b+:8]; wd[8*b+:8] = i_apb_pwdata[8*b+:8]; end
        sh[i] = n & tab_rw(i_apb_paddr);
        case (i)
          2: if (wd[0]) begin flr(0, 1); flr(1, 1); end
          4: clr = wd[8:0];
          64, 128: begin if (!n[0] && o[0]) stopc[u]++; if (wd[1]) flr(u, 1); else if (wd[2]) flr(u, 0); end
          70, 134: begin if (wd[4]) fsy[u] = 0; if (wd[5]) fhu[u] = 0; end
          71: begin pqn = 1; pdn = wd; end
          73, 137: flr(u, 0);
          default: ;
        endcase
      end
    end else o_apb_pready = 0;
    pq = pqn; pd = pdn;
    // crossings into the APB domain
    for (int v = 0; v < 2; v++) begin
      for (int e = 0; e < 5; e++) begin
        if (evp[v][e][(ap-k_ev-2)&63] != evp[v][e][(ap-k_ev-3)&63]) case (e)
          0: set[v == 0 ? 1 : 4] = 1; 1: begin set[5] = 1; fsy[v] = 1; end 2: begin set[6] = 1; fhu[v] = 1; end
          3: if (sh[2][4] == v[0]) set[7] = 1; default: set[8] = 1; endcase
        evp[v][e][ap & 63] = jit(8 + v * 5 + e, evc[v][e] != evp[v][e][(ap-1)&63]) ? evp[v][e][(ap-1)&63] : evc[v][e];
      end
      kk = v == 0 ? rc[0] : wc[1];
      m2a[v][ap & 63] = jit(v, kk != m2a[v][(ap-1)&63]) ? m2a[v][(ap-1)&63] : kk;
      for (int k = 7; k > 0; k--) bsy[v][k] = bsy[v][k-1];
      bsy[v][0] = st[v] != OFF;
      if (fl_p[v] && fl_m[v] == fl_c[v]) begin fl_b[v]++; if (fl_b[v] > k_fl) begin fl_p[v] = 0; fl_b[v] = 0; if (fl_sr[v]) fsy[v] = 0; fl_sr[v] = 0; end end
    end
    raw = set | (raw & ~clr);
    ap++;
  endfunction

  // ------------------------------------------------------------ master clock domain
  function int wpl(int u, logic [31:0] m); int n; n = 0; for (int i = 0; i < cf[u].nslot; i++) n += int'(m[i]);
    return cf[u].mono ? (n > 0 ? 1 : 0) : cf[u].pack ? (n + 1) / 2 : n; endfunction
  function bit ready(int u);
    int w; w = wpl(u, mkp[u][(mp-k_mask)&31]);
    if (w > DEPTH) return 1;
    return u == 0 ? (a2m[0][(mp-SD)&31] - rc[0]) / cf[0].nl >= w : DEPTH - (wc[1] - a2m[1][(mp-SD)&31] + resv + cf[1].nl - 1) / cf[1].nl >= w;
  endfunction
  // a receiver with auto restart decides about the frame at the first sample edge (REQ-FUNC-032)
  bit dfr;
  function void rx_room(); bit r; dfr = 0; if (st[1] != RUN || pos[1] != 0 || errp[1]) return;
    r = ready(1); take[1] = r; if (!r && !skp[1]) evc[1][0]++; skp[1] = !r; rtake = r; if (r) resv += wpl(1, mke[1]) * cf[1].nl;
  endfunction
  function void begin_frame(int u);
    bit r; r = ready(u); mke[u] = mkp[u][(mp-k_mask)&31]; if (u == 0) begin mue = mup[SD]; half[0] = 0; got[0] = 0; end
    take[u] = !errp[u] && st[u] != ERR;
    if (u == 1 && cf[1].aut && !errp[1]) begin dfr = 1; rtake = 0; rmask = mke[1]; return; end
    if (cf[u].aut && !errp[u]) begin take[u] = r; if (!r && !skp[u]) evc[u][0]++; skp[u] = !r; end
    if (u == 1) begin rtake = take[1]; rmask = mke[1]; if (rtake && (cf[1].aut || cf[1].ondem)) resv += wpl(1, mke[1]) * cf[1].nl; end
  endfunction
  function logic [31:0] smp(logic [31:0] w, bit h);
    logic [31:0] x; x = w;
    if (cf[0].pack) begin x = h ? {w[31:16], 16'd0} : {w[15:0], 16'd0}; if (!cf[0].align) x <<= 16 - cf[0].dataw; end
    else if (!cf[0].align) x <<= 32 - cf[0].dataw;
    return cf[0].dataw >= 32 ? x : x & ~(32'hFFFF_FFFF >> cf[0].dataw);
  endfunction
  function void tx_slot();
    int s, k; bit need; s = pos[0] / cf[0].slotw; zslot = 1;
    for (int i = 0; i < 4; i++) shf[i] = 0;
    if (!mke[0][s] || !take[0] || errp[0]) return;
    need = cf[0].mono ? !got[0] : cf[0].pack ? !half[0] : 1;
    if (need) begin
      if (a2m[0][(mp-SD)&31] - rc[0] < cf[0].nl) begin evc[0][0]++; errp[0] = 1; if (!cf[0].ms) begin st[0] = ERR; end return; end
      for (int i = 0; i < 4; i++) if (cf[0].lm[i]) begin cw[0][i] = mem[0][rc[0] % 4096]; rc[0]++; end
      got[0] = 1;
    end
    for (int i = 0; i < 4; i++) if (cf[0].lm[i]) shf[i] = mue ? 0 : smp(cw[0][i], half[0]);
    if (cf[0].pack) half[0] = !half[0];
    zslot = 0;
  endfunction
  function void tx_out();
    int b, s;
    if (st[0] == OFF) begin o_sdo = 0; o_sdo_oe = 0; return; end
    if (st[0] == RUN && pos[0] >= 0) begin
      b = pos[0] % cf[0].slotw; s = pos[0] / cf[0].slotw;
      for (int i = 0; i < 4; i++) o_sdo[i] = shf[i][31-b];
      o_sdo_oe = cf[0].tri_ ? mke[0][s] && !(errp[0]) && !(cf[0].padz && b >= cf[0].dataw) : 1;
    end else begin o_sdo = 0; o_sdo_oe = !cf[0].tri_; end
    if (cf[0].lpbk) o_sdo_oe = 0;
  endfunction
  function void rx_ctx(int u);      // sample context of the current bit
    rx_t x; x = 0;
    if (u == 1 && st[1] == RUN && pos[1] >= 0) begin x.v = 1; x.slot = pos[1] / cf[1].slotw; x.b = pos[1] % cf[1].slotw; x.last = x.b == cf[1].slotw - 1; x.flast = pos[1] == cf[1].n - 1; x.first = pos[1] == 0; x.m = rmask[x.slot]; x.tk = rtake; end
    rp[0] = x;
  endfunction
  function void rx_smp(rx_t x, logic [3:0] d);
    logic [31:0] v; int w; logic [31:0] acc; bit pushit;
    if (!x.v) return;
    if (x.first) begin half[1] = 0; got[1] = 0; fz = 1; end
    w = cf[1].dataw;
    if (x.b == 0) for (int i = 0; i < 4; i++) ra[i] = 0;
    if (x.b < w) for (int i = 0; i < 4; i++) begin ra[i] = {ra[i][30:0], d[i]}; if (x.m && cf[1].lm[i] && d[i]) fz = 0; end
    if (x.b == w - 1 && x.m && !(cf[1].mono && got[1])) begin
      got[1] = 1; pushit = !cf[1].pack || half[1];
      for (int i = 0; i < 4; i++) begin
        v = ra[i];
        if (cf[1].pack) begin
          if (cf[1].align) v = (v << (16 - w)) & 32'hFFFF; else if (cf[1].sext && v[w-1]) v |= (32'hFFFF << w) & 32'hFFFF;
          if (half[1]) cw[1][i][31:16] = v[15:0]; else cw[1][i] = v;
        end else begin if (cf[1].align) v = v << (32 - w); else if (cf[1].sext && w < 32 && v[w-1]) v |= 32'hFFFF_FFFF << w; cw[1][i] = v; end
      end
      if (cf[1].pack) half[1] = !half[1];
      if (pushit && x.tk && !errp[1]) begin
        if (!cf[1].aut && !cf[1].ondem && (wc[1] - a2m[1][(mp-SD)&31] + cf[1].nl - 1) / cf[1].nl > DEPTH - 1) begin evc[1][0]++; errp[1] = 1; if (!cf[1].ms) st[1] = ERR; end
        else begin for (int i = 0; i < 4; i++) if (cf[1].lm[i]) begin mem[1][wc[1] % 4096] = cw[1][i]; wc[1]++; end if (cf[1].aut || cf[1].ondem) resv -= cf[1].nl; end
      end
    end
    if (x.flast) begin
      if (resv < 0 || !(cf[1].aut || cf[1].ondem)) resv = 0;
      if (cf[1].nfrm > 0) begin if (fz) begin if (silc < cf[1].nfrm) silc++; if (silc == cf[1].nfrm && !silf) begin evc[1][4]++; silf = 1; end end else begin silc = 0; silf = 0; end end
    end
  endfunction
  function void set_ws(int u); wsk[u] = wsc[u] > 0 ? cf[u].alv : !cf[u].alv; endfunction
  function bit can(int u); return (!stp[u] || k_nostop != 0) && !errp[u] && (!cf[u].ondem || ready(u)) && !(k_gap != 0 && $urandom_range(3) == 0); endfunction
  // launch edge
  function void launch(int u);
    bit fe; fe = 0;
    if (wsc[u] > 0) wsc[u]--;
    if (st[u] == RUN) begin
      if (needw[u]) begin needw[u] = 0; evc[u][1]++; st[u] = ARM; pos[u] = 0; if (u == 1) begin rtake = 0; resv = 0; end end
      else begin
        pos[u]++;
        if (pos[u] == cf[u].n) begin
          evc[u][3]++;
          if (cf[u].ms) begin
            if (nxt[u]) begin nxt[u] = 0; pos[u] = 0; begin_frame(u); if (u == 0) tx_slot(); end else begin st[u] = ARM; fe = 1; end
          end else begin
            if (stp[u]) begin off(u); return; end
            if (cf[u].early) begin
              if (nxt[u]) begin nxt[u] = 0; pos[u] = 0; begin_frame(u); if (u == 0) tx_slot(); end else begin evc[u][1]++; st[u] = ARM; end
            end else begin pos[u] = 0; needw[u] = 1; begin_frame(u); if (u == 0) tx_slot(); end
          end
        end else if (u == 0 && pos[0] >= 0 && pos[0] % cf[0].slotw == 0) begin if (pos[0] == 0) begin_frame(0); tx_slot(); end
        else if (u == 1 && pos[1] == 0) begin_frame(1);
      end
    end
    if (cf[u].ms) begin
      if (st[u] == ARM && stp[u] && k_nostop == 0) begin off(u); return; end
      if (cf[u].early) begin
        if (st[u] == RUN && pos[u] == cf[u].n - 1 && can(u)) begin nxt[u] = 1; wsc[u] = cf[u].syncw; end
        else if (st[u] == ARM && can(u)) begin st[u] = RUN; pos[u] = -1; wsc[u] = cf[u].syncw; end
      end else if (st[u] == ARM && can(u)) begin st[u] = RUN; pos[u] = 0; wsc[u] = cf[u].syncw; begin_frame(u); if (u == 0) tx_slot(); end
      set_ws(u);
    end
  endfunction
  function void wsedge(int u);
    if (st[u] == ARM) begin
      st[u] = RUN; if (cf[u].early) pos[u] = -1; else begin pos[u] = 0; begin_frame(u); if (u == 0) tx_slot(); end
    end else if (st[u] == RUN) begin
      if (needw[u]) needw[u] = 0; else if (cf[u].early && pos[u] == cf[u].n - 1 && !nxt[u]) nxt[u] = 1; else evc[u][1]++;
    end
  endfunction
  function void mst();
    bit c, p, w, wp, L, S, ed; int o; bit g[2]; logic [3:0] dn; bit nb; int kk;
    mp++;
    // crossings into the master clock domain
    for (int u = 0; u < 2; u++) begin
      kk = u == 0 ? wc[0] : rc[1];
      a2m[u][mp & 31] = jit(2 + u, kk != a2m[u][(mp-1)&31]) ? a2m[u][(mp-1)&31] : kk;
      for (int k = 7; k > 0; k--) stopp[u][k] = stopp[u][k-1];
      stopp[u][0] = stopc[u];
      mkp[u][mp & 31] = sh[bs(u,4)];
      // pins, with a random extra cycle when they change
      nb = u == 0 ? i_bclk_tx : i_bclk_rx; if (jit(4 + u, nb != pb[u][0])) nb = !nb; pb[u] = {pb[u][6:0], nb};
      nb = u == 0 ? i_ws_tx : i_ws_rx; pw[u] = {pw[u][6:0], nb};
      ob[u] = {ob[u][6:0], bck[u]}; ow[u] = {ow[u][6:0], wsk[u]}; oo[u] = {oo[u][6:0], st[u] == ARM || st[u] == RUN || st[u] == ERR};
    end
    for (int k = 7; k > 0; k--) begin mup[k] = mup[k-1]; psd[k] = psd[k-1]; pso[k] = pso[k-1]; end
    mup[0] = sh[64][11] && AUD_EN != 0; psd[0] = i_sdi; pso[0] = o_sdo;
    for (int k = 7; k > 0; k--) rp[k] = rp[k-1];
    rp[0] = 0;
    for (int u = 0; u < 2; u++) if (built(u)) begin
      o = 1 - u;
      // flush and soft reset
      if (fl_p[u] && fl_m[u] != fl_c[u]) begin enp[u]++; if (enp[u] > SD) begin enp[u] = 0; fl_m[u] = fl_c[u]; mreset(u);
        if (u == 1) for (int k = 0; k < 8; k++) rp[k].tk = 0;
        if (fl_sr[u]) begin off(u); if (k_lvl == 2) bck[u] = 0; end else begin if (errp[u] && (!cf[u].ms || st[u] != RUN)) begin st[u] = st[u] == OFF ? OFF : ARM; pos[u] = 0; end errp[u] = 0; take[u] = 0; skp[u] = 0; if (u == 1) begin dfr = 0; rtake = 0; resv = 0; for (int k = 0; k < 8; k++) rp[k].tk = 0; end end end end
      if (stopp[u][SD-1] != stopp[u][SD]) if (st[u] != OFF) stp[u] = 1;
      // start
      if (st[u] == OFF && sh[bs(u,0)][0] && !fl_p[u]) snp[u]++; else snp[u] = 0;
    end
    for (int u = 0; u < 2; u++) begin
      o = 1 - u;
      g[u] = snp[u] > SD + k_snap && (!sh[bs(u,0)][13] || !(TX_EN != 0 && RX_EN != 0) || (snp[o] > SD + k_snap && sh[bs(o,0)][13]));
    end
    for (int u = 0; u < 2; u++) if (built(u)) begin
      o = 1 - u; L = 0; S = 0; ed = 0;
      if (st[u] == OFF) begin
        if (g[u]) begin off(u); if (u == 1) begin silc = 0; silf = 0; end cf[u] = snap(u); st[u] = ARM; hc[u] = 0; hd[u] = 0; if (cf[u].ms) begin bck[u] = cf[u].bpol; wsk[u] = !cf[u].alv; oek[u] = !cf[u].lpbk; end else bck[u] = 0;
          // frame sync level at the start
          pwd[u] = cf[u].sh && cf[o].ms ? oo[o][SD] && ow[o][SD] == cf[u].alv : (cf[u].sh ? pw[o][SD] : pw[u][SD]) == cf[u].alv; end
      end else begin
        if (cf[u].ms) begin
          cnt[u]++; if (cnt[u] == cf[u].div + ((k_early != 0 && $urandom_range(20) == 0) ? 1 : 0)) begin cnt[u] = 0; bck[u] = !bck[u]; if (bck[u] == cf[u].bpol) L = 1; else S = 1; end else if (cnt[u] > cf[u].div) cnt[u] = 0;
        end else begin
          if (cf[u].sh && cf[o].ms) begin c = ob[o][SD]; p = ob[o][SD+1]; w = ow[o][SD]; if (!oo[o][SD]) begin c = cf[u].bpol; w = !cf[u].alv; end if (!oo[o][SD+1]) p = cf[u].bpol; end
          else if (cf[u].sh) begin c = pb[o][SD]; p = pb[o][SD+1]; w = pw[o][SD+1]; end
          else begin c = pb[u][SD]; p = pb[u][SD+1]; w = pw[u][SD+1]; end
          L = c != p && c == cf[u].bpol; S = c != p && c != cf[u].bpol; ed = (w == cf[u].alv) && !pwd[u]; pwd[u] = w == cf[u].alv;
        end
        // hung timer
        if (L || S || ed) begin hc[u] = 0; hd[u] = 0; end else hc[u]++;
        if (cf[u].tmo > 0 && hc[u] == 256 * cf[u].tmo && !hd[u]) begin evc[u][2]++; hd[u] = 1; end
        if (L) launch(u);
        if (st[u] != OFF && !cf[u].ms) begin
          if (stp[u] && (st[u] == ARM || st[u] == ERR)) off(u); else if (ed) wsedge(u);
        end
        if (st[u] == ARM && errp[u] && !cf[u].ms) st[u] = ERR;
        if (u == 1 && S && st[1] == RUN) begin
          if (dfr) rx_room();
          rx_ctx(1);
          if (!cf[1].ms) begin dn = cf[1].lpbk ? (cf[0].ms ? pso[SD] : o_sdo) : psd[SD]; rx_smp(rp[0], dn); rp[0] = 0; end
        end
      end
      if (u == 1 && cf[1].ms && rp[SD].v) begin rx_smp(rp[SD], cf[1].lpbk ? o_sdo : psd[SD-1]); end
    end
    if (TX_EN != 0) tx_out();
  endfunction
  endclass
endpackage

module stream_maker #(
  parameter int TX_EN = 1, RX_EN = 1, TX_LINES = 1, RX_LINES = 1, DEPTH = 16, MAX_SLOTS = 32, FMT_EXT_EN = 1, PACK_EN = 1,
  parameter int MASTER_EN = 1, ONDEM_EN = 1, TRI_EN = 1, HUNG_EN = 1, DMA_EN = 1, LINE_EN = 1, AUD_EN = 1, LPBK_EN = 1,
  parameter int SYNC_DEPTH = 2
) (
  input logic i_clk_apb, i_rst_n_apb, i_clk_mclk, i_rst_n_mclk,
  input logic i_apb_psel, i_apb_penable, i_apb_pwrite, input logic [15:0] i_apb_paddr, input logic [31:0] i_apb_pwdata,
  input logic [3:0] i_apb_pstrb, input logic [2:0] i_apb_pprot,
  output logic o_apb_pready, o_apb_pslverr, output logic [31:0] o_apb_prdata,
  input logic i_protect_en, i_slverr_en,
  output logic o_bclk_tx, o_bclk_tx_oe, input logic i_bclk_tx, output logic o_ws_tx, o_ws_tx_oe, input logic i_ws_tx,
  output logic [3:0] o_sdo, output logic o_sdo_oe,
  output logic o_bclk_rx, o_bclk_rx_oe, input logic i_bclk_rx, output logic o_ws_rx, o_ws_rx_oe, input logic i_ws_rx,
  input logic [3:0] i_sdi,
  output logic o_int_i2s, o_int_i2s_tx, o_int_i2s_rx,
  output logic o_dma_tx_req, o_dma_tx_single, o_dma_rx_req, o_dma_rx_single, input logic i_dma_tx_ack, i_dma_rx_ack
);
  stream_maker_pkg::maker c;
  initial c = new(TX_EN, RX_EN, TX_LINES, RX_LINES, DEPTH, MAX_SLOTS, FMT_EXT_EN, PACK_EN, MASTER_EN, ONDEM_EN, TRI_EN, HUNG_EN, DMA_EN, LINE_EN, AUD_EN, LPBK_EN, SYNC_DEPTH);
  task automatic oa(); o_apb_pready <= c.o_apb_pready; o_apb_pslverr <= c.o_apb_pslverr; o_apb_prdata <= c.o_apb_prdata; o_int_i2s <= c.o_int_i2s; o_int_i2s_tx <= c.o_int_i2s_tx; o_int_i2s_rx <= c.o_int_i2s_rx; o_dma_tx_req <= c.o_dma_tx_req; o_dma_tx_single <= c.o_dma_tx_single; o_dma_rx_req <= c.o_dma_rx_req; o_dma_rx_single <= c.o_dma_rx_single; endtask
  task automatic om(); o_bclk_tx <= c.bck[0]; o_ws_tx <= c.wsk[0]; o_bclk_tx_oe <= c.oek[0]; o_ws_tx_oe <= c.oek[0]; o_bclk_rx <= c.bck[1]; o_ws_rx <= c.wsk[1]; o_bclk_rx_oe <= c.oek[1]; o_ws_rx_oe <= c.oek[1]; o_sdo <= c.o_sdo; o_sdo_oe <= c.o_sdo_oe; endtask
  task automatic ins(); c.i_rst_n_apb = i_rst_n_apb; c.i_rst_n_mclk = i_rst_n_mclk; c.i_apb_psel = i_apb_psel; c.i_apb_penable = i_apb_penable; c.i_apb_pwrite = i_apb_pwrite; c.i_apb_paddr = i_apb_paddr; c.i_apb_pwdata = i_apb_pwdata; c.i_apb_pstrb = i_apb_pstrb; c.i_apb_pprot = i_apb_pprot; c.i_protect_en = i_protect_en; c.i_slverr_en = i_slverr_en; c.i_bclk_tx = i_bclk_tx; c.i_ws_tx = i_ws_tx; c.i_bclk_rx = i_bclk_rx; c.i_ws_rx = i_ws_rx; c.i_sdi = i_sdi; c.i_dma_tx_ack = i_dma_tx_ack; c.i_dma_rx_ack = i_dma_rx_ack; endtask
  always @(negedge i_rst_n_apb) begin c.arst(); c.arl = 0; oa(); end
  always @(negedge i_rst_n_mclk) begin c.mrst(); c.mrl = 0; om(); end
  always @(posedge i_clk_apb) begin ins(); if (i_rst_n_apb) begin if (c.arl < 2) c.arl++; else c.apb(); end oa(); end
  always @(posedge i_clk_mclk) begin ins(); if (i_rst_n_mclk) begin if (c.mrl < 2) c.mrl++; else c.mst(); end om(); end
endmodule
