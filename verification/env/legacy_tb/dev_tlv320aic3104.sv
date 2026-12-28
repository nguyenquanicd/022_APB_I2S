`timescale 1ns/1ps
// Model of the audio serial interface of the TI TLV320AIC3104 codec (verification only).
// Written from the datasheet SLAS510G (February 2021) only: section 8.6 (timing), figures 8-1 to 8-4, section
// 10.3.2 (formats). Not from the RTL and not from the specification of the I2S IP. It is not a model of the
// manufacturer: TI offers none (verification/docs/model_register.json, DEV-01).
//   mode   : 0 I2S, 1 left-justified (left while WCLK is high), 2 right-justified, 3 DSP (data valid at the falling edge)
//   master : 1 the codec makes BCLK and WCLK; clocks per frame 2 x wl, or 256 with c256
//   lowv   : 0 numbers for IOVDD = 3.3 V, 1 numbers for IOVDD = 1.1 V
//   ofs    : clocks from the start of the frame to the first data bit; tri: DOUT released outside the data bits
// The outputs change at the latest time of the datasheet; before it they carry the wrong level. An input that misses
// its setup or hold time is taken with the wrong level and counted.
// Not modeled: registers and I2C, analog path, PLL, unequal bit clock periods of 20 and 24 bits as master.
module dev_tlv320aic3104 (
  input  logic bclk_i,
  input  logic wclk_i,
  input  logic din,
  output logic bclk_o,
  output logic wclk_o,
  output logic clk_oe,
  output logic dout,
  output logic dout_oe
);
  int  mode = 0, wl = 16, ofs = 0;
  bit  master = 0, c256 = 0, lowv = 0, tri_en = 0, run = 0;
  real ws_dly = -1.0;                                 // WCLK delay as master, ns; negative: latest time of the datasheet
  real hp = 100.0;                                    // half period of BCLK as master, ns
  // received words (DAC side) with their channel, sent words (ADC side)
  logic [31:0] dac_w [$], adc_w [$];
  bit          dac_ch [$];                            // 0 left, 1 right
  logic [31:0] src [$];                               // words to send: left, right, left, ...
  int  v_su_ws = 0, v_h_ws = 0, v_su_di = 0, v_h_di = 0, v_hi = 0, v_lo = 0, n_short = 0, n_bits = 0;
  real min_su_di = 1.0e6, min_h_di = 1.0e6;

  // datasheet numbers in ns: 3.3 V / 1.1 V
  function automatic real t_su();  return master ? (lowv ? 30.0 : 6.0) : (lowv ? 10.0 : 6.0); endfunction
  function automatic real t_h();   return master ? (lowv ? 30.0 : 6.0) : (lowv ? 10.0 : 6.0); endfunction
  function automatic real t_suw(); return lowv ? 10.0 : ((mode == 3) ? 8.0 : 6.0); endfunction
  function automatic real t_hw();  return lowv ? 10.0 : ((mode == 3) ? 8.0 : 6.0); endfunction
  function automatic real t_w();   return lowv ? 70.0 : 35.0; endfunction
  function automatic real d_ws();  return (ws_dly >= 0.0) ? ws_dly : lowv ? 50.0 : 15.0; endfunction             // master
  function automatic real d_do();                                                     // from BCLK
    if (master) return (mode == 3) ? (lowv ? 50.0 : 15.0) : (lowv ? 50.0 : 20.0);     // from WCLK in I2S, LJF, RJF: the later one
    return lowv ? 50.0 : ((mode == 1 || mode == 2) ? 35.0 : 20.0);                    // slave; LJF also from WCLK
  endfunction

  wire bck = master ? bclk_o : bclk_i;
  wire wck = master ? wclk_o : wclk_i;
  assign clk_oe = master & run;
  function automatic int half(); return c256 ? 128 : wl; endfunction

  // ---- clocks as master: WCLK changes after the launch edge of BCLK
  initial begin
    int k;
    bclk_o = 1'b1; wclk_o = 1'b1;
    forever begin
      wait (master && run);
      bclk_o = (mode == 3) ? 1'b0 : 1'b1; wclk_o = (mode == 0) ? 1'b1 : 1'b0; k = 0; #(4.0 * hp);
      while (master && run) begin
        bclk_o = (mode == 3) ? 1'b1 : 1'b0;           // launch edge
        begin
          automatic logic w = (mode == 0) ? (k >= half()) : (mode == 3) ? (k == 0) : (k < half());
          wclk_o <= #(d_ws()) w;
        end
        #(hp); bclk_o = (mode == 3) ? 1'b0 : 1'b1; #(hp);
        k = (k + 1) % (2 * half());
      end
    end
  end

  // ---- position of the bit: ch and pos of the bit taken at the last sample edge
  logic ws_s = 0; bit ch = 0; int pos = 1000000; bit seen = 0;
  logic [31:0] sh, cur [0:1]; bit used = 0;
  real t_ws = 0.0, t_di = 0.0, t_samp = -1.0e6, t_edge = 0.0; bit w_late = 0;
  always @(wck) begin
    if (run && !master && seen && ($realtime - t_samp) < t_hw()) v_h_ws++;
    t_ws = $realtime;
  end
  always @(din) begin
    if (run && used && ($realtime - t_samp) < min_h_di) min_h_di = $realtime - t_samp;
    if (run && used && ($realtime - t_samp) < t_h()) v_h_di++;
    t_di = $realtime;
  end

  function automatic bit in_word(input int p);
    int q; q = p - ofs;
    if (mode == 2) return 0;                          // right-justified words are taken at the end of the half frame
    return (q >= 0) && (q < ((mode == 3) ? 2 * wl : wl));
  endfunction

  logic [31:0] rj [0:63];
  always @(bck) if (run) begin
    automatic real now = $realtime;
    automatic bit  samp = (mode == 3) ? (bck === 1'b0) : (bck === 1'b1);
    if (!master && t_edge != 0.0) begin
      if (bck === 1'b0 && now - t_edge < t_w()) v_hi++;
      if (bck === 1'b1 && now - t_edge < t_w()) v_lo++;
    end
    t_edge = now;
    if (samp) begin
      automatic logic wn = wck, b = din;
      automatic bit   st = 0, nch = ch;
      if (!master && seen && now - t_ws < t_suw()) v_su_ws++;
      // start of a channel: I2S one clock after the change of WCLK, the others with the change
      case (mode)
        0: begin st = seen && (ws_s !== prev_eff); nch = ws_s; end
        1, 2: begin st = seen && (wn !== ws_s); nch = ~wn; end
        default: begin st = seen && wn && !ws_s; nch = 0; end
      endcase
      if (st) begin
        if (mode == 2 && pos < 1000 && pos + 1 >= wl) push(ch, sh);
        else if (mode != 2 && pos < 1000 && pos + 1 < ofs + ((mode == 3) ? 2 * wl : wl) && dac_w.size() > 0) n_short++;   // after the first whole word
        pos = 0; ch = nch;
      end else if (pos < 1000000) pos++;
      prev_eff = (mode == 0) ? ws_s : wn;
      used = (pos < 1000000) && (mode == 2 || in_word(pos));
      if (used) begin
        n_bits++;
        if (now - t_di < min_su_di) min_su_di = now - t_di;
        if (now - t_di < t_su()) begin v_su_di++; b = ~b; end
      end
      sh = {sh[30:0], b};
      if (in_word(pos)) begin
        if ((pos - ofs) == wl - 1) push((mode == 3) ? 1'b0 : ch, sh);
        if (mode == 3 && (pos - ofs) == 2 * wl - 1) push(1'b1, sh);
      end
      ws_s = wn; seen = 1; t_samp = now;
    end else begin
      // launch edge: the level is not valid until the output delay has passed
      dout = ~dout;
      launch <= #(d_do()) ~launch;
    end
  end
  logic prev_eff = 0; logic launch = 0;
  function automatic void push(input bit c, input logic [31:0] v);
    dac_w.push_back((wl >= 32) ? v : (v & ((32'h1 << wl) - 1))); dac_ch.push_back(c);
  endfunction

  // ---- DOUT: the bit for the next sample edge
  bit loaded = 0;
  always @(launch) if (run) begin
    automatic bit st, nch; automatic int p, q; automatic bit on;
    case (mode)
      0: begin st = seen && (ws_s !== prev_eff); nch = ws_s; end
      1, 2: begin st = seen && (wck !== ws_s); nch = ~wck; end
      default: begin st = seen && wck && !ws_s; nch = 0; end
    endcase
    if (!st) nch = ch;
    p = st ? 0 : ((pos < 1000000) ? pos + 1 : pos);
    if (st && nch == 0) begin
      for (int i = 0; i < 2; i++) begin cur[i] = (src.size() > 0) ? src.pop_front() : 32'h0; adc_w.push_back(cur[i]); end
      loaded = 1;
    end
    q = p - ofs - ((mode == 2) ? half_len() - wl : 0);
    on = loaded && (q >= 0) && (q < ((mode == 3) ? 2 * wl : wl));
    if (on) begin
      if (mode == 3) dout = cur[q / wl][wl - 1 - (q % wl)];
      else dout = cur[nch][wl - 1 - q];
    end else dout = 1'b0;
    dout_oe = on || !tri_en;
  end
  int rj_half = 32;                                    // clocks of half a frame on the bus, right-justified as slave
  function automatic int half_len(); return master ? half() : rj_half; endfunction

  initial begin dout = 1'b0; dout_oe = 1'b0; end
  task automatic clear();
    begin
      dac_w.delete(); dac_ch.delete(); adc_w.delete(); src.delete(); seen = 0; pos = 1000000; loaded = 0; used = 0; prev_eff = 0; ws_s = 0;
      v_su_ws = 0; v_h_ws = 0; v_su_di = 0; v_h_di = 0; v_hi = 0; v_lo = 0; n_short = 0; n_bits = 0; min_su_di = 1.0e6; min_h_di = 1.0e6;
      t_edge = 0.0; dout_oe = 1'b0; dout = 1'b0;
    end
  endtask
  function automatic int viol(); return v_su_ws + v_h_ws + v_su_di + v_h_di + v_hi + v_lo; endfunction
endmodule
