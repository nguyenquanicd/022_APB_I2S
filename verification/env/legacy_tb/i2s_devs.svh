// =====================================================================================
// Group P: the IP with models of real parts on its serial pins (plan 7). The device models are written from the
// datasheets (dev_tlv320aic3104.sv, dev_pcm5102a.sv, dev_sph0645lm4h.sv); TEST-058 uses the I2S controller of Analog
// Devices. Expected words are the numbered words of this file; no signal inside the design is read.
// =====================================================================================
int  brd = 0;                 // 0 none, 1 IP transmitter makes the clocks, 2 codec c1 makes them, 3 IP receiver makes them, 4 ADI
wire bus_bclk = (brd == 3) ? (bclk_rx_oe & bclk_rx) : (bclk_tx_oe & bclk_tx);      // released pins: pull-down
wire bus_ws   = (brd == 3) ? (ws_rx_oe & ws_rx) : (ws_tx_oe & ws_tx);
wire bus_tx   = sdo_oe & sdo0;
wire c1_bo, c1_wo, c1_co, c1_do, c1_oe, c2_bo, c2_wo, c2_co, c2_do, c2_oe, m0_d, m0_oe, m1_d, m1_oe;
wire adi_b, adi_w, adi_so;
dev_tlv320aic3104 c1 (.bclk_i(bus_bclk), .wclk_i(bus_ws), .din(bus_tx), .bclk_o(c1_bo), .wclk_o(c1_wo), .clk_oe(c1_co), .dout(c1_do), .dout_oe(c1_oe));
dev_tlv320aic3104 c2 (.bclk_i(bus_bclk), .wclk_i(bus_ws), .din(bus_tx), .bclk_o(c2_bo), .wclk_o(c2_wo), .clk_oe(c2_co), .dout(c2_do), .dout_oe(c2_oe));
dev_pcm5102a      dac (.bck(bus_bclk), .lrck(bus_ws), .din(bus_tx));
dev_sph0645lm4h   m0 (.bclk(bus_bclk), .ws(bus_ws), .sel(1'b0), .data(m0_d), .oe(m0_oe));
dev_sph0645lm4h   m1 (.bclk(bus_bclk), .ws(bus_ws), .sel(1'b1), .data(m1_d), .oe(m1_oe));
assign ext_on      = (brd != 0);
assign ext_bclk    = (brd == 2) ? (c1_co & c1_bo) : (brd == 4) ? adi_b : 1'b0;
assign ext_ws      = (brd == 2) ? (c1_co & c1_wo) : (brd == 4) ? adi_w : 1'b0;
assign ext_sd      = (brd == 4) ? adi_so : ((c1_oe & c1_do) | (c2_oe & c2_do) | (m0_oe & m0_d) | (m1_oe & m1_d));
int n_cont = 0;               // cycles in which two parts drive the same line
always @(posedge clk_mclk) if ((c1_oe && c2_oe && c1.run && c2.run) || (m0_oe && m1_oe)) n_cont++;

// Numbered words: an odd factor gives a different word for each number, and it is never 0
function automatic logic [31:0] wv(input int k, input int wl);
  return ((k + 1) * 32'h9E3779B1) & dmk(wl);
endfunction
typedef logic [31:0] wq_t [$];
wq_t txw, rxw;                // words to send with line 0, words received on line 0
longint dv_t0 = 0; logic [31:0] dv_ctl = 0; bit dv_go = 0;       // unit 0 is enabled by the loop at this time (one APB master)
int  rx_oth = 0;              // words of the other lines that are not 0
// One software loop: keep the transmit FIFO filled with txw, empty the receive FIFO into rxw; stop after nrx words
task automatic dv_loop(input int nrx, input longint lim_ns, output int nw);
  logic [31:0] v; longint te; bit busy;
  begin
    te = $time + lim_ns; nw = 0; busy = 1;
    while (busy && $time < te) begin
      busy = 0;
      if (dv_go) begin busy = 1; if ($time >= dv_t0) begin dv_go = 0; unit_en(0, dv_ctl); end end
      if (TX_EN != 0 && nw < txw.size()) begin
        busy = 1; rd32(U(0, R_STS), v);
        if (v[27:16] + LINES <= DEPTH * LINES) begin for (int l = 0; l < LINES; l++) wr32(U(0, R_DATA), (l == 0) ? txw[nw] : 32'h0); nw++; end
      end
      if (nrx > 0 && rxw.size() < nrx) begin
        busy = 1; rd32(U(1, R_STS), v);
        if (v[27:16] >= LINES) for (int l = 0; l < LINES; l++) begin rd32(U(1, R_DATA), v); if (l == 0) rxw.push_back(v); else if (v != 0) rx_oth++; end
      end
    end
  end
endtask
// Compare a received stream with the sent one: g may begin with zeros and up to msh words late, then every word must
// follow without a gap. md: words of a frame; the place in the frame must be the same. bad = 9999: no word found.
task automatic dv_cmp(input wq_t g, input wq_t e, input int md, input int msh, input int off, output int bad, output int cnt);
  int i0, j;
  begin
    bad = 0; cnt = 0; i0 = 0; j = 0;
    while (i0 < g.size() && g[i0] === 32'h0) i0++;
    if (i0 >= g.size()) bad = 9999;
    else begin
      while (j < e.size() && j <= msh && g[i0] !== e[j]) j++;
      if (j >= e.size() || j > msh) begin bad = 9999; $display("    first word %h at %0d is not in the sent list", g[i0], i0); end
      else begin
        if (((i0 + off) % md) != (j % md)) bad++;
        for (int k = 0; i0 + k < g.size() && j + k < e.size(); k++) begin
          cnt++; if (g[i0 + k] !== e[j + k]) begin bad++; if (bad <= 2) $display("    word %0d: %h, sent %h", k, g[i0 + k], e[j + k]); end
        end
      end
    end
  end
endtask
task automatic dv_start(input logic [31:0] ctl);
  begin dv_ctl = ctl; dv_t0 = $time + 400 * TM_PS / 1000; dv_go = 1; end
endtask
task automatic dv_reset();
  begin
    c1.run = 0; c2.run = 0; dac.run = 0; m0.run = 0; m1.run = 0; brd = 0; feat_reset(0); wait_m(40);
    c1.clear(); c2.clear(); dac.clear(); m0.clear(); m1.clear();
    c1.master = 0; c2.master = 0; c1.tri_en = 0; c2.tri_en = 0; c1.ofs = 0; c2.ofs = 0; c1.lowv = 0; c2.lowv = 0; c1.c256 = 0; c1.ws_dly = -1.0; dv_go = 0;
    txw.delete(); rxw.delete(); rx_oth = 0; n_cont = 0;
  end
endtask
// first channel of the codec stream: 0 when the first DAC word that is not 0 is a left word at an even place
function automatic int dv_off();
  return (c1.dac_ch.size() > 0) ? int'(c1.dac_ch[0]) : 0;
endfunction
function automatic string mode_nm(input int m);
  case (m) 0: return "I2S"; 1: return "left-justified"; 3: return "DSP"; default: return "?"; endcase
endfunction

// One run with codec c1 as slave and the IP as master, both directions. fmt, sw, fse: frame of the IP
task automatic codec_slave_case(input int mode, input int wl, input int fmt, input int nslot, input int slot_w, input logic [31:0] mask,
                                input int bpol, input int div, input int ofs, input bit lowv, input int n, input int swap, input string nm);
  int nw, b1, n1, b2, n2; longint lim;
  begin
    dv_reset(); brd = 1; c1.mode = mode; c1.wl = wl; c1.ofs = ofs; c1.lowv = lowv;
    for (int i = 0; i < n; i++) begin txw.push_back(wv(i, wl)); c1.src.push_back(wv(i + 3000, wl)); end
    for (int u = 0; u < 2; u++) cfg_unit(u, fmt, nslot, slot_w, wl, 0, 0, mask, div, bpol, 1, 0, 0, 1);
    for (int i = 0; i < LINES; i++) wr32(U(0, R_DATA), (i == 0) ? txw[0] : 0);
    void'(txw.pop_front());                                       // the first word is in the FIFO before the start
    c1.run = 1; unit_en(1, (1 << C_SHR) | (1 << C_AUTO));
    lim = longint'(n / 2 + 8) * nslot * slot_w * 2 * div * TM_PS / 1000;
    dv_start((1 << C_ROLE) | (1 << C_AUTO)); dv_loop(n - 8, lim + 4000, nw);
    wait_m(4 * nslot * slot_w * 2 * div); txw.push_front(wv(0, wl));
    dv_cmp(c1.dac_w, txw, 2, 6, dv_off() ^ swap, b1, n1);
    dv_cmp(rxw, c1.adc_w, 2, 6, swap, b2, n2);
    check(b1 == 0 && n1 >= n - 8, $sformatf("%s: codec takes %0d words, %0d wrong", nm, n1, b1));
    check(b2 == 0 && n2 >= n - 16, $sformatf("%s: IP takes %0d codec words, %0d wrong", nm, n2, b2));
    check(c1.viol() == 0, $sformatf("%s: datasheet times broken: WS setup %0d hold %0d, data setup %0d hold %0d, clock high %0d low %0d", nm,
                                    c1.v_su_ws, c1.v_h_ws, c1.v_su_di, c1.v_h_di, c1.v_hi, c1.v_lo));
    check(c1.n_short == 0 && rx_oth == 0, $sformatf("%s: %0d short words, %0d words on unused lines", nm, c1.n_short, rx_oth));
    c1.run = 0; wr32(U(0, R_CTRL), 0); wr32(U(1, R_CTRL), 0);
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-053  Codec TLV320AIC3104 as slave, I2S and left-justified
Priority            : 1 (main use of the IP: stereo codec)
Purpose             : the IP as clock master exchanges every word with a codec in both directions, inside the datasheet times
Requirements        : REQ-FUNC-003 to REQ-FUNC-006, REQ-FUNC-009, REQ-FUNC-011, REQ-FUNC-017, REQ-FUNC-019
Configuration       : builds with both units and a master; left-justified needs PARA_I2S_FMT_EXT_EN; half frames of 128 clocks
                      need PARA_I2S_MAX_SLOTS = 8 or more
Software flow       : 1 reset; 2 configure both units; 3 write the first words; 4 enable the receiver on the shared clock,
                      then the transmitter as master; 5 poll the status, write and read words
Stimulus            : 16, 20, 24 and 32 bits in slots of 16 and 32 clocks; bit clock half period 80 ns, and 40 ns once;
                      numbered words in both directions; codec outputs change at the latest time of the datasheet
Checks (deadline: length of the stream plus 8 frames)
  P53-1 the codec takes all words without a gap, left and right correct   (REQ-FUNC-003 to 006)
  P53-2 the IP receives the codec words without a gap, left and right correct (REQ-FUNC-003, REQ-FUNC-009, REQ-FUNC-019)
  P53-3 no setup, hold or clock width of the datasheet is broken          (SLAS510G section 8.6)
  P53-4 no word is cut short; lines without a part receive 0              (REQ-FUNC-003)
  P53-5 preset 2: the first word of a frame is the RIGHT word of this part, because the preset starts with the frame
        sync low (REQ-FUNC-005) and the part has left while it is high. Preset 4 with two slots fits the part.
Expected end state  : streams ended, no error
Defect targeted     : frame format that fits the specification but not a real part
Oracle              : dev_tlv320aic3104.sv, qualified by tb_dev_qual.sv
Replay              : verificationbuild.sh p --group=P ; Vtb_i2s +TEST=T053 +SEED=1
Waveform            : +TEST=T053 +SHORT +VCD=<file> runs one I2S case
--------------------------------------------------------------------------------------- */
task automatic t_dev_codec_slave();
  localparam int WL [0:4] = '{16, 16, 20, 24, 32};
  localparam int SL [0:4] = '{16, 32, 32, 32, 32};
  bit sh;
  begin
    begin_test("TEST-053 codec TLV320AIC3104 as slave", "REQ-FUNC-003..006 REQ-FUNC-017 REQ-FUNC-019");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin();
    if (TX_EN != 0 && RX_EN != 0 && MASTER_EN != 0) begin
      for (int k = 0; k < (sh ? 1 : 5); k++) codec_slave_case(0, WL[k], 1, 2, SL[k], 32'h3, 0, 8, 0, 0, sh ? 24 : 48, 0, $sformatf("P53 I2S %0d in %0d", WL[k], SL[k]));
      if (!sh) begin
        codec_slave_case(0, 16, 1, 2, 16, 32'h3, 0, 4, 0, 0, 48, 0, "P53 I2S 16, bit clock 12.5 MHz");
        if (FMT_EXT_EN != 0) begin
          for (int k = 0; k < 5; k++) codec_slave_case(1, WL[k], 4, 2, SL[k], 32'h3, 0, 8, 0, 0, 48, 0, $sformatf("P53 left-justified (preset 4) %0d in %0d", WL[k], SL[k]));
          codec_slave_case(1, 16, 2, 2, 32, 32'h3, 0, 8, 0, 0, 48, 1, "P53-5 left-justified preset 2, channels exchanged");
          if (MAX_SLOTS >= 8) begin
            codec_slave_case(0, 16, 1, 8, 32, 32'h11, 0, 5, 0, 0, 32, 0, "P53 I2S 16 in half frames of 128");
            codec_slave_case(0, 24, 1, 4, 32, 32'h05, 0, 5, 0, 0, 32, 0, "P53 I2S 24 in half frames of 64");
          end
        end
      end
    end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-054  Codecs as slave in DSP mode and on a TDM bus of 256 clocks
Priority            : 2
Purpose             : DSP frames, and two codecs that share both data lines in different slots
Requirements        : REQ-FUNC-007, REQ-FUNC-008, REQ-FUNC-011, REQ-FUNC-033
Configuration       : builds with both units, a master and PARA_I2S_FMT_EXT_EN; TDM needs PARA_I2S_MAX_SLOTS = 16 or more
Software flow       : as TEST-053; custom format for DSP (frame sync one clock with the MSB), TDM preset with slot mask,
                      inverted bit clock, tri-state bit set
Stimulus            : DSP 16 and 32 bits; TDM 256 clocks: codec 1 at clock 1, codec 2 at clock 129, 16 and 32 bits
Checks (deadline: length of the stream plus 8 frames)
  P54-1 to 4 DSP: as P53-1 to P53-4                                       (REQ-FUNC-008)
  P54-5 TDM: each codec takes only its own words, in order                (REQ-FUNC-007, REQ-FUNC-011)
  P54-6 TDM: the IP receives the words of both codecs in slot order       (REQ-FUNC-011)
  P54-7 the two codecs never drive the line at the same time, no datasheet time is broken
  P54-8 the IP releases its line in every clock that no codec listens to  (REQ-FUNC-033)
Defect targeted     : slot position and release of a shared line
Oracle              : two instances of dev_tlv320aic3104.sv, qualified by tb_dev_qual.sv
Replay              : verificationbuild.sh p --group=P ; Vtb_i2s +TEST=T054 +SEED=1
Waveform            : +TEST=T054 +SHORT +VCD=<file> runs the TDM case with 32 bits
--------------------------------------------------------------------------------------- */
int oe_k = 1000000, oe_wrong = 0, oe_right = 0; logic oe_ws = 0;
always @(negedge bus_bclk) if (brd == 1 && c2.run) begin          // sample edge of the DSP mode
  if (bus_ws && !oe_ws) oe_k = 0; else oe_k++;
  oe_ws = bus_ws;
  if (oe_k < 256) begin
    automatic bit own = (oe_k >= c1.ofs && oe_k < c1.ofs + 2 * c1.wl) || (oe_k >= c2.ofs && oe_k < c2.ofs + 2 * c2.wl);
    if (sdo_oe !== own) oe_wrong++; else oe_right++;
  end
end
task automatic t_dev_codec_tdm();
  int nw, b, m, n, k; wq_t e1, e2, er; bit sh;
  begin
    begin_test("TEST-054 codecs in DSP and TDM mode", "REQ-FUNC-007 REQ-FUNC-008 REQ-FUNC-011 REQ-FUNC-033");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin();
    if (TX_EN != 0 && RX_EN != 0 && MASTER_EN != 0 && FMT_EXT_EN != 0) begin
      if (!sh) begin
        codec_slave_case(3, 16, 0, 2, 16, 32'h3, 1, 8, 0, 0, 48, 0, "P54 DSP 16");
        codec_slave_case(3, 32, 0, 2, 32, 32'h3, 1, 8, 0, 0, 48, 0, "P54 DSP 32");
        if (MAX_SLOTS >= 4) codec_slave_case(3, 16, 3, 4, 16, 32'h3, 1, 8, 1, 0, 48, 0, "P54 DSP 16, one clock late (preset 3)");
      end
      if (MAX_SLOTS >= 16) for (int w = 0; w < 2; w++) if (!sh || w == 1) begin
        dv_reset(); brd = 1; n = 64; e1.delete(); e2.delete(); er.delete(); oe_wrong = 0; oe_right = 0; oe_k = 1000000; oe_ws = 0;
        c1.mode = 3; c2.mode = 3; c1.wl = w ? 32 : 16; c2.wl = c1.wl; c1.ofs = 1; c2.ofs = 129; c1.tri_en = 1; c2.tri_en = 1; k = c1.wl;
        for (int i = 0; i < n; i++) begin
          txw.push_back(wv(i, k)); if (i % 4 < 2) e1.push_back(wv(i, k)); else e2.push_back(wv(i, k));
          er.push_back(wv(i + 3000, k)); if (i % 4 < 2) c1.src.push_back(wv(i + 3000, k)); else c2.src.push_back(wv(i + 3000, k));
        end
        for (int u = 0; u < 2; u++) cfg_unit(u, 5, 256 / k, k, k, 0, 0, w ? 32'h33 : 32'h0303, 5, 1, 1, 0, 0, 1);
        c1.run = 1; c2.run = 1; unit_en(1, (1 << C_SHR) | (1 << C_AUTO));
        for (int i = 0; i < LINES; i++) wr32(U(0, R_DATA), (i == 0) ? txw[0] : 0);
        void'(txw.pop_front());
        dv_start((1 << C_ROLE) | (1 << C_AUTO) | ((TRI_EN != 0) ? 1 << C_TRI : 0)); dv_loop(n - 8, longint'(n / 4 + 8) * 256 * 100 + 4000, nw);
        wait_m(256 * 10 * 2);
        dv_cmp(c1.dac_w, e1, 2, 4, dv_off(), b, m); check(b == 0 && m >= n / 2 - 6, $sformatf("P54-5 %0d bits: codec 1 takes %0d words, %0d wrong", k, m, b));
        dv_cmp(c2.dac_w, e2, 2, 4, 0, b, m);        check(b == 0 && m >= n / 2 - 6, $sformatf("P54-5 %0d bits: codec 2 takes %0d words, %0d wrong", k, m, b));
        dv_cmp(rxw, er, 4, 8, 0, b, m);             check(b == 0 && m >= n - 16, $sformatf("P54-6 %0d bits: IP takes %0d words of both codecs, %0d wrong", k, m, b));
        check(n_cont == 0 && c1.viol() == 0 && c2.viol() == 0, $sformatf("P54-7 %0d bits: %0d cycles with two drivers, %0d and %0d broken times", k, n_cont, c1.viol(), c2.viol()));
        if (TRI_EN != 0) check(oe_wrong == 0 && oe_right > 256 * 8, $sformatf("P54-8 %0d bits: output enable wrong in %0d of %0d clocks", k, oe_wrong, oe_wrong + oe_right));
        c1.run = 0; c2.run = 0; wr32(U(0, R_CTRL), 0); wr32(U(1, R_CTRL), 0);
      end
    end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-055  Codec TLV320AIC3104 as clock master, smallest clock ratio at 3.3 V and 1.1 V
Priority            : 1 (the slave transmitter has the smallest margin of the IP)
Purpose             : measure the bit clock at which a real codec still takes every bit of the slave transmitter
Requirements        : REQ-FUNC-018, DEC-031 (section 7.1), section 17
Configuration       : builds with both units; DSP needs PARA_I2S_FMT_EXT_EN; master clock 100 MHz; no pad delay
Software flow       : 1 reset; 2 configure both units as slaves; 3 write words; 4 enable both; 5 poll, write and read
Stimulus            : codec as master, data at the latest time of the datasheet; half periods from 40 to 100 ns
Checks (deadline: length of the stream plus 8 frames). Limit L = (PARA_I2S_SYNC_DEPTH + 1) master clock cycles
+ W + set-up time; W = 0.1 cycle is the time before the clock edge in which the synchronizer model may take the old level
  P55-1 half period of L or more, and ratio of DEC-031 or more: the codec takes every word (REQ-FUNC-018)
  P55-2 the same runs: the IP receives every codec word                   (REQ-FUNC-018)
  P55-3 the same runs: no set-up or hold time is broken
  P55-4 the smallest set-up time that is measured is at least half period - (PARA_I2S_SYNC_DEPTH + 1) cycles - W
  P55-5 1.1 V at a half period of 40 ns breaks the set-up time of 30 ns: the test can see the limit
  P55-6 no sync error cause                                               (REQ-FUNC-022)
  P55-7 frame sync at the latest time of the datasheet (15 ns at 3.3 V, 50 ns at 1.1 V, both below 0.8 of the bit clock
        period, section 17.1.2), bit clock period 200 ns, 5 phases to the master clock: every word is right in both directions
        P55-1 to 6 use a frame sync delay of 8 ns, so that they measure the data path only
Defect targeted     : clock ratio limit that ignores the set-up time of a real part; frame sync later than the bit clock
Oracle              : dev_tlv320aic3104.sv, qualified by tb_dev_qual.sv
Replay              : verificationbuild.sh p --group=P ; Vtb_i2s +TEST=T055 +SEED=1 ; the table of the sweep is in the log
Waveform            : +TEST=T055 +SHORT +VCD=<file> runs one case of P55-7 at 1.1 V
--------------------------------------------------------------------------------------- */
task automatic t_dev_codec_master();
  int nw, b1, n1, b2, n2, n; real hp, tsu, lim, ratio; bit must, sh, lv, late; logic [31:0] v; real msu;
  begin
    begin_test("TEST-055 codec TLV320AIC3104 as clock master", "REQ-FUNC-018 REQ-FUNC-022 DEC-031");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin();
    if (TX_EN != 0 && RX_EN != 0) for (int m = 0; m < 2; m++) for (int lvi = 0; lvi < 2; lvi++) for (int s = 0; s < 12; s++)
      if ((m == 0 || FMT_EXT_EN != 0) && (!sh || (m == 0 && lvi == 1 && s == 11))) begin
        lv = lvi[0]; n = 48; late = (s >= 7); hp = late ? 100.0 : 40.0 + 10.0 * s + 0.13; tsu = lv ? 30.0 : 6.0;
        lim = (SYNC_DEPTH + 1.1) * TM_PS / 1000.0 + tsu; ratio = 2000.0 * hp / TM_PS;
        must = (hp >= lim) && (ratio >= ((SYNC_DEPTH == 3) ? 10.0 : 8.0));
        dv_reset(); brd = 2; c1.mode = m ? 3 : 0; c1.wl = 16; c1.lowv = lv; c1.master = 1; c1.hp = hp; c1.ws_dly = late ? -1.0 : 8.0;
        for (int i = 0; i < n; i++) begin txw.push_back(wv(i, 16)); c1.src.push_back(wv(i + 3000, 16)); end
        for (int u = 0; u < 2; u++) cfg_unit(u, m ? 0 : 1, 2, 16, 16, 0, 0, 32'h3, 2, m, 1, 0, 0, 1);
        wait_m(4); wr32(R_IRAW, 32'hFFFF);
        for (int i = 0; i < LINES; i++) wr32(U(0, R_DATA), (i == 0) ? txw[0] : 0);
        void'(txw.pop_front());
        unit_en(0, 1 << C_AUTO); unit_en(1, 1 << C_AUTO);
        fork
          begin wait_m(2); dv_loop(n - 8, longint'((n / 2 + 8) * 64.0 * hp) + 4000, nw); end
          begin wait_m(400); if (late) #(2.0 * (s - 7) + 0.5); c1.run = 1; end
        join
        wait_m(int'(128.0 * hp / 10.0)); rd32(R_IRAW, v); txw.push_front(wv(0, 16));
        dv_cmp(c1.dac_w, txw, 2, 6, dv_off(), b1, n1); dv_cmp(rxw, c1.adc_w, 2, 6, 0, b2, n2); msu = c1.min_su_di;
        if (late) begin
          $display("  LATE WS %s %s frame sync %0.1f ns after the bit clock, phase %0.1f ns: codec %0d wrong, IP %0d wrong, sync error %0d", mode_nm(c1.mode), lv ? "1.1 V" : "3.3 V", c1.d_ws(), 2.0 * (s - 7) + 0.5, b1, b2, v[I_SYNC]);
          check(b1 == 0 && n1 >= n - 8 && b2 == 0 && n2 >= n - 16 && !v[I_SYNC], $sformatf("P55-7 %s frame sync %0.1f ns after the bit clock, phase %0.1f ns: codec %0d of %0d words wrong, IP %0d of %0d wrong, sync error %0d", mode_nm(c1.mode), c1.d_ws(), 2.0 * (s - 7) + 0.5, b1, n1, b2, n2, v[I_SYNC]));
        end else begin
        $display("  SWEEP %s %s half period %5.1f ns ratio %4.1f: codec %s (%0d wrong), IP %s (%0d wrong), smallest set-up %5.1f ns of %4.1f, hold %5.1f ns, broken times %0d%s",
                 mode_nm(c1.mode), lv ? "1.1 V" : "3.3 V", hp, ratio, (b1 == 0 && n1 >= n - 8) ? "ok" : "BAD", b1, (b2 == 0 && n2 >= n - 16) ? "ok" : "BAD", b2, msu, tsu, c1.min_h_di, c1.viol(), must ? "" : " (below the limit)");
        if (must) begin
          check(b1 == 0 && n1 >= n - 8, $sformatf("P55-1 %s %0.1f V half period %0.1f: codec takes %0d words, %0d wrong", mode_nm(c1.mode), lv ? 1.1 : 3.3, hp, n1, b1));
          check(b2 == 0 && n2 >= n - 16, $sformatf("P55-2 %s %0.1f V half period %0.1f: IP takes %0d words, %0d wrong", mode_nm(c1.mode), lv ? 1.1 : 3.3, hp, n2, b2));
          check(c1.v_su_di == 0 && c1.v_h_di == 0, $sformatf("P55-3 %s %0.1f V half period %0.1f: set-up broken %0d times, hold %0d times", mode_nm(c1.mode), lv ? 1.1 : 3.3, hp, c1.v_su_di, c1.v_h_di));
          check(!v[I_SYNC], "P55-6 no sync error cause");
        end
        if (ratio >= ((SYNC_DEPTH == 3) ? 10.0 : 8.0))
          check(msu >= hp - (SYNC_DEPTH + 1.1) * TM_PS / 1000.0 - 0.01, $sformatf("P55-4 half period %0.1f: smallest set-up time %0.1f ns", hp, msu));
        if (lv && s == 0 && m == 0) check(c1.v_su_di > 0, "P55-5 1.1 V and 40 ns: the broken set-up time is seen");
        end
        c1.run = 0; wr32(U(0, R_CTRL), 0); wr32(U(1, R_CTRL), 0);
      end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-056  Converter PCM5102A: clock rates and behavior at an underrun
Priority            : 1 (a converter without control port mutes itself when the clocks break)
Purpose             : the part plays every word at 32, 48 and 64 clocks per frame, and an underrun does not mute it when
                      automatic restart is set
Requirements        : REQ-FUNC-003 to REQ-FUNC-006, REQ-FUNC-014, REQ-FUNC-017, REQ-FUNC-027, REQ-FUNC-032
Configuration       : builds with a transmitter and a master; left-justified needs PARA_I2S_FMT_EXT_EN (preset 4)
Software flow       : 1 reset; 2 configure; 3 write words; 4 enable as master; 5 stop writing (underrun), write again;
                      6 without automatic restart: disable, flush, write, enable
Stimulus            : 16 in 16, 16 in 24, 24 in 24, 24 in 32 and 32 in 32 bits; an underrun of about 10 frames
Checks (deadline: length of the stream plus 8 frames)
  P56-1 the part plays after 16 frames and then takes every word, left and right correct (SLAS859C section 9.3.2)
  P56-2 no frame has a wrong number of bit clocks, the part never mutes   (REQ-FUNC-017)
  P56-3 underrun with automatic restart: no wrong frame, no mute, words go on in order (REQ-FUNC-032)
  P56-4 underrun without automatic restart: no wrong frame; the frame sync stops and the part mutes once (REQ-FUNC-014, 027)
  P56-5 after flush and a new start the part plays again and takes every word
Defect targeted     : cut frame or stopped clock at an underrun
Oracle              : dev_pcm5102a.sv, qualified by tb_dev_qual.sv
Replay              : verificationbuild.sh p --group=P ; Vtb_i2s +TEST=T056 +SEED=1
Waveform            : +TEST=T056 +SHORT +VCD=<file> runs the underrun with automatic restart
--------------------------------------------------------------------------------------- */
task automatic dac_start(input int f, input int wl, input int sl, input int first, input int n, input bit au);
  begin
    txw.delete(); for (int i = 0; i < n; i++) txw.push_back(wv(first + i, wl));
    cfg_unit(0, f ? 4 : 1, 2, sl, wl, 0, 0, 32'h3, 4, 0, 1, 0, 0, 1);
    for (int i = 0; i < 2 * LINES; i++) wr32(U(0, R_DATA), (i % LINES == 0) ? txw[i / LINES] : 0);
    void'(txw.pop_front()); void'(txw.pop_front());
    unit_en(0, (1 << C_ROLE) | (au ? 1 << C_AUTO : 0));
  end
endtask
task automatic dac_cmp(input int wl, input int first, input int n, output int bad, output int cnt);
  wq_t e;
  begin
    for (int i = 0; i < n; i++) e.push_back(wv(first + i, wl) << (32 - wl));
    dv_cmp(dac.out_w, e, 2, 44, (dac.out_ch.size() > 0) ? int'(dac.out_ch[0]) : 0, bad, cnt);
  end
endtask
task automatic t_dev_dac();
  localparam int WL [0:4] = '{16, 16, 24, 24, 32};
  localparam int SL [0:4] = '{16, 24, 24, 32, 32};
  int nw, b, m, n; bit sh; longint fr;
  begin
    begin_test("TEST-056 converter PCM5102A", "REQ-FUNC-003..006 REQ-FUNC-014 REQ-FUNC-017 REQ-FUNC-032");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); n = 80;
    if (TX_EN != 0 && MASTER_EN != 0) begin
      for (int f = 0; f < 2; f++) for (int k = 0; k < 5; k++) if (!sh && (f == 0 || FMT_EXT_EN != 0)) begin
        dv_reset(); brd = 1; dac.fmt = f[0]; dac.run = 1; fr = 2 * SL[k] * 80;
        dac_start(f, WL[k], SL[k], 0, n, 1); dv_loop(0, 50 * fr, nw); wait_m(int'(fr / 10) * (DEPTH / 2 + 1));   // the words that are still in the FIFO
        dac_cmp(WL[k], 0, n, b, m);
        check(b == 0 && m >= n - 44 && dac.playing, $sformatf("P56-1 %s %0d in %0d: %0d words played, %0d wrong", f ? "left-justified" : "I2S", WL[k], SL[k], m, b));
        check(dac.n_bad == 0 && dac.n_mute == 0 && dac.ratio == 2 * SL[k], $sformatf("P56-2 %s %0d in %0d: %0d wrong frames, %0d mutes, %0d clocks per frame", f ? "left-justified" : "I2S", WL[k], SL[k], dac.n_bad, dac.n_mute, dac.ratio));
        dac.run = 0; wr32(U(0, R_CTRL), 0);
      end
      for (int au = 1; au >= 0; au--) if (!sh || au == 1) begin
        dv_reset(); brd = 1; dac.fmt = 0; dac.run = 1; fr = 32 * 80;
        dac_start(0, 16, 16, 0, n, au[0]); dv_loop(0, 50 * fr, nw); wait_m(int'(fr / 10) * (DEPTH / 2 + 12));      // the FIFO runs empty for about 10 frames
        if (au == 1) begin
          check(dac.n_bad == 0 && dac.n_mute == 0 && dac.playing, $sformatf("P56-3 underrun with automatic restart: %0d wrong frames, %0d mutes", dac.n_bad, dac.n_mute));
          txw.delete(); for (int i = 0; i < n; i++) txw.push_back(wv(500 + i, 16));
          dac.out_w.delete(); dac.out_ch.delete(); dv_loop(0, 50 * fr, nw); wait_m(int'(fr / 10) * (DEPTH / 2 + 4));
          dac_cmp(16, 500, n, b, m); check(b == 0 && m == n && dac.n_bad == 0 && dac.n_mute == 0, $sformatf("P56-3 words after the underrun: %0d, %0d wrong, %0d mutes", m, b, dac.n_mute));
        end else begin
          check(dac.n_bad == 0 && dac.n_mute == 1 && !dac.playing, $sformatf("P56-4 underrun without automatic restart: %0d wrong frames, %0d mutes", dac.n_bad, dac.n_mute));
          wr32(U(0, R_CTRL), 0); wait_busy(0, 0); flush_unit(0); dac.out_w.delete(); dac.out_ch.delete();
          dac_start(0, 16, 16, 500, n, 1); dv_loop(0, 50 * fr, nw); wait_m(int'(fr / 10) * (DEPTH / 2 + 4));
          dac_cmp(16, 500, n, b, m);
          check(b == 0 && m >= n - 44 && dac.playing && dac.n_bad == 0, $sformatf("P56-5 new start: %0d words played, %0d wrong, %0d wrong frames", m, b, dac.n_bad));
        end
        dac.run = 0; wr32(U(0, R_CTRL), 0);
      end
    end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-057  Two microphones SPH0645LM4H-B on one line
Priority            : 1 (the part changes its data at the sampling edge and holds them for 7 ns only)
Purpose             : the receiver as clock master takes every sample of two microphones that share a data line
Requirements        : REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-009, REQ-FUNC-017, REQ-FUNC-036
Configuration       : builds with a receiver and a master; sign extension needs PARA_I2S_AUD_EN
Software flow       : 1 reset; 2 configure the receiver, 2 slots of 32 bits; 3 enable as master; 4 poll and read
Stimulus            : bit clock periods of 260, 320 and 480 ns; 24 and 32 bits taken; positive and negative samples
Checks (deadline: length of the stream plus 8 frames)
  P57-1 left words: the samples of microphone 0 in order, without a gap   (REQ-FUNC-003, REQ-FUNC-004)
  P57-2 right words: the samples of microphone 1 in order, without a gap
  P57-3 no clock width, period, frame sync or frame length of the datasheet is broken (REQ-FUNC-017)
  P57-4 the microphones never drive the line together
  P57-5 32 bits taken: the 8 bits behind the word are 0 (released line with a pull-down)
  P57-6 with sign extension the word is the sample in two's complement    (REQ-FUNC-036)
Defect targeted     : sampling after the edge, one bit shift of a part that changes data at the rising edge
Oracle              : two instances of dev_sph0645lm4h.sv, qualified by tb_dev_qual.sv
Replay              : verificationbuild.sh p --group=P ; Vtb_i2s +TEST=T057 +SEED=1
Waveform            : +TEST=T057 +SHORT +VCD=<file> runs the first case
--------------------------------------------------------------------------------------- */
task automatic t_dev_mics();
  localparam int DV [0:2] = '{13, 16, 24};
  int nw, n, b, m, neg; bit sh, sx; wq_t g [0:1], e [0:1]; int low; logic [31:0] w;
  begin
    begin_test("TEST-057 two microphones SPH0645LM4H-B", "REQ-FUNC-003 REQ-FUNC-004 REQ-FUNC-009 REQ-FUNC-036");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin(); n = sh ? 8 : 32;
    if (RX_EN != 0 && MASTER_EN != 0) for (int k = 0; k < 3; k++) for (int dw = 24; dw <= 32; dw += 8) if (!sh || (k == 0 && dw == 24)) begin
      sx = (dw == 24) && (AUD_EN != 0); dv_reset(); brd = 3; neg = 0; low = 0;
      for (int c = 0; c < 2; c++) begin g[c].delete(); e[c].delete(); end
      for (int i = 0; i < n + 4; i++) begin m0.src.push_back(wv(i, 18)); m1.src.push_back(wv(i + 700, 18)); end
      cfg_unit(1, 1, 2, 32, dw, 0, 0, 32'h3, DV[k], 0, 1, 0, 0, 1);
      m0.run = 1; m1.run = 1; unit_en(1, (1 << C_ROLE) | (1 << C_AUTO) | (sx ? 1 << C_SEXT : 0));
      dv_loop(2 * n, longint'(n + 8) * 64 * 2 * DV[k] * 10, nw);
      for (int i = 0; i < rxw.size(); i++) begin
        w = rxw[i]; if (dw == 32) begin if (w[7:0] != 0) low++; w = w >> 8; end
        if (sx) begin if (w[31]) neg++; if (w[31:24] !== {8{w[23]}}) low++; w = w & 32'h00FFFFFF; end
        g[i % 2].push_back(w);
      end
      for (int i = 0; i < m0.sent.size(); i++) e[0].push_back(m0.sent[i]);
      for (int i = 0; i < m1.sent.size(); i++) e[1].push_back(m1.sent[i]);
      for (int c = 0; c < 2; c++) begin
        dv_cmp(g[c], e[c], 1, 2, 0, b, m);
        check(b == 0 && m >= n - 3, $sformatf("P57-%0d divider %0d, %0d bits: microphone %0d gives %0d samples, %0d wrong", c + 1, DV[k], dw, c, m, b));
      end
      check(m0.viol() == 0 && m1.viol() == 0, $sformatf("P57-3 divider %0d: broken times: period %0d, width %0d, frame sync %0d, length %0d", DV[k], m0.v_t, m0.v_w, m0.v_ws, m0.v_len));
      check(n_cont == 0 && m0.n_frames > 0 && m1.n_frames > 0, $sformatf("P57-4 divider %0d: %0d cycles with two drivers", DV[k], n_cont));
      if (dw == 32) check(low == 0, $sformatf("P57-5 divider %0d: %0d words with a bit behind the sample", DV[k], low));
      if (sx) check(low == 0 && neg > 0, $sformatf("P57-6 divider %0d: %0d words with a wrong sign, %0d negative words", DV[k], low, neg));
      m0.run = 0; m1.run = 0; wr32(U(1, R_CTRL), 0);
    end
    end_test();
  end
endtask

/* ---------------------------------------------------------------------------------------
TEST-058  I2S controller of Analog Devices as clock master
Priority            : 1 (the only partner that was designed by another company)
Purpose             : both units of the IP as slaves exchange words with axi_i2s_adi, also when they start inside a running
                      frame and when either side stops and starts again
Requirements        : REQ-FUNC-002 to REQ-FUNC-004, REQ-FUNC-018, REQ-FUNC-022, REQ-FUNC-025, REQ-FUNC-027
Configuration       : builds with both units, macro ADI_MODEL. The VHDL files are not part of this repository (GPL-2.0);
                      verificationadi.sh converts them. Without them the test says SKIPPED and makes no check.
Software flow       : 1 reset; 2 configure both units as slaves; 3 write words; 4 enable; 5 poll, write, read;
                      6 disable, poll busy, flush, enable again
Stimulus            : 24 bits in slots of 32; data clock 25 MHz, bit clock 6.25 MHz; the units start at 12 places of a frame
Checks (deadline: length of the stream plus 8 frames)
  P58-1 the ADI receiver takes the words of the IP without a gap, left and right correct (REQ-FUNC-003, REQ-FUNC-004)
  P58-2 the IP receives the words of the ADI transmitter without a gap, left and right correct
  P58-3 a sync error cause exactly when the ADI controller cut a half frame (counted on the wire) (REQ-FUNC-022)
  P58-4 the same after the IP was stopped, flushed and started again      (REQ-FUNC-027)
  P58-5 the same after the ADI controller was stopped and started again
Defect targeted     : a reading of the protocol that the IP and its own models share
Oracle              : RTL of Analog Devices, commit c4c1fdc, unmodified, converted by GHDL (verification/docs/model_register.json)
Replay              : verificationadi.sh ; verificationbuild.sh p --group=P ; Vtb_i2s +TEST=T058 +SEED=1
Waveform            : +TEST=T058 +SHORT +VCD=<file> runs the first start
--------------------------------------------------------------------------------------- */
`ifdef ADI_MODEL
logic adi_clk = 0, adi_dclk = 0, adi_rst_n = 0, adi_ten = 0, adi_ren = 0, adi_rack = 0; wire adi_tack, adi_rstb; wire [23:0] adi_rd;
wq_t adi_src, adi_sent, adi_got; logic [23:0] adi_td = 0; logic adi_tstb = 0;
always #4 adi_clk = ~adi_clk;             // 125 MHz system clock
always #20 adi_dclk = ~adi_dclk;          // 25 MHz data clock
adi_i2s_24 u_adi (.clk(adi_clk), .resetn(adi_rst_n), .data_clk(adi_dclk), .bclk_o(adi_b), .lrclk_o(adi_w), .sdata_o(adi_so), .sdata_i(bus_tx),
  .tx_enable(adi_ten), .tx_ack(adi_tack), .tx_stb(adi_tstb), .tx_data(adi_td), .rx_enable(adi_ren), .rx_ack(adi_rack), .rx_stb(adi_rstb),
  .rx_data(adi_rd), .bclk_div_rate(8'd1), .lrclk_div_rate(8'd31));
always @(posedge adi_clk) begin
  if (adi_tack && adi_src.size() > 0) begin adi_sent.push_back(32'(adi_td)); void'(adi_src.pop_front()); end
  adi_tstb <= (adi_src.size() > 0); adi_td <= (adi_src.size() > 0) ? adi_src[0][23:0] : 24'h0;
  adi_rack <= adi_rstb & ~adi_rack;
  if (adi_rstb && !adi_rack) adi_got.push_back(32'(adi_rd));
end
// Decoder of the wire, by hand from the Philips specification: MSB one clock after the change of the word select, left = low
wq_t aw_w; bit aw_ch [$]; int aw_n = 1000, aw_cut = 0; bit aw_ok = 0; logic aw_l = 0; logic [23:0] aw_s = 0;
always @(posedge adi_b) begin
  aw_s = {aw_s[22:0], adi_so};
  if (aw_n == 24) begin aw_w.push_back(32'(aw_s)); aw_ch.push_back(aw_l); end
  if (adi_w !== aw_l) begin if (aw_n == 32) aw_ok = 1; else if (aw_ok) aw_cut++; aw_n = 1; aw_l = adi_w; end else aw_n++;
end
task automatic adi_run(input int first, input int n, input string nm);
  int nw, b, m, i0, fc; logic [31:0] v; wq_t e;
  begin
    aw_w.delete(); aw_ch.delete(); aw_cut = 0;
    txw.delete(); rxw.delete(); e.delete(); for (int i = 0; i < n; i++) begin txw.push_back(wv(first + i, 24)); e.push_back(wv(first + i, 24)); end
    adi_got.delete(); adi_sent.delete(); adi_src.delete(); for (int i = 0; i < 200; i++) adi_src.push_back(wv(first + 5000 + i, 24));
    wr32(R_IRAW, 32'hFFFF);
    for (int i = 0; i < LINES; i++) wr32(U(0, R_DATA), (i == 0) ? txw[0] : 0);
    void'(txw.pop_front()); unit_en(0, 1 << C_AUTO); unit_en(1, 1 << C_AUTO); adi_ten = 1; adi_ren = 1;
    dv_loop(n - 8, longint'(n / 2 + 10) * 64 * 160, nw); wait_m(64 * 16 * (4 + 0)); rd32(R_IRAW, v);
    dv_cmp(adi_got, e, 1, 6, 0, b, m); check(b == 0 && m >= n - 8, $sformatf("P58-1 %s: ADI receiver takes %0d words, %0d wrong", nm, m, b));
    dv_cmp(rxw, adi_sent, 1, 150, 0, b, m);
    i0 = 0; fc = -1; while (i0 < rxw.size() && rxw[i0] === 32'h0) i0++;
    if (i0 < rxw.size()) for (int i = 0; i < aw_w.size() && fc < 0; i++) if (aw_w[i] === rxw[i0]) fc = int'(aw_ch[i]);
    check(b == 0 && m >= n - 16 && fc == i0 % 2, $sformatf("P58-2 %s: IP takes %0d words, %0d wrong, word %0d is from channel %0d", nm, m, b, i0, fc));
    check(v[I_SYNC] == (aw_cut > 0), $sformatf("P58-3 %s: sync error cause %0d, %0d cut half frames on the wire", nm, v[I_SYNC], aw_cut));
  end
endtask
`else
assign adi_b = 1'b0, adi_w = 1'b0, adi_so = 1'b0;
`endif
task automatic t_dev_adi();
  bit sh;
  begin
    begin_test("TEST-058 I2S controller of Analog Devices", "REQ-FUNC-002..004 REQ-FUNC-018 REQ-FUNC-022 REQ-FUNC-027");
    sh = $test$plusargs("SHORT"); if (sh) wf_begin();
`ifdef ADI_MODEL
    if (TX_EN != 0 && RX_EN != 0) for (int p = 0; p < (sh ? 1 : 12); p++) begin
      dv_reset(); brd = 4; adi_ten = 0; adi_ren = 0; adi_rst_n = 0; adi_src.delete(); #200 adi_rst_n = 1; #400; aw_ok = 0;
      for (int u = 0; u < 2; u++) cfg_unit(u, 1, 2, 32, 24, 0, 0, 32'h3, 2, 0, 1, 0, 0, 1);
      if (p > 0) begin adi_src.push_back(32'h1); adi_ten = 1; adi_ren = 1; wait_m(2048 + p * 87); end        // the ADI controller already runs
      adi_run(100 * p, 32, $sformatf("start %0d", p));
      if (p < 3) begin
        unit_dis(0); unit_dis(1); flush_unit(0); flush_unit(1); wait_m(100 * p);
        adi_run(100 * p + 50, 32, $sformatf("P58-4 IP restart %0d", p));
        adi_ten = 0; adi_ren = 0; wait_m(3000 + 77 * p); flush_unit(0, 1 | 1 << C_AUTO); flush_unit(1, 1 | 1 << C_AUTO); wait_m(50);
        adi_run(100 * p + 2000, 32, $sformatf("P58-5 ADI restart %0d", p));
      end
      adi_ten = 0; adi_ren = 0; wr32(U(0, R_CTRL), 0); wr32(U(1, R_CTRL), 0);
    end
`else
    $display("  SKIPPED: TEST-058 needs the files of Analog Devices (verificationadi.sh)");
`endif
    brd = 0;
    end_test();
  end
endtask
