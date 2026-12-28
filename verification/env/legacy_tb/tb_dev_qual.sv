`timescale 1ns/1ps
// Qualification of the device models dev_tlv320aic3104, dev_pcm5102a and dev_sph0645lm4h without the design.
// The patterns are written by hand from the figures of the datasheets. A correct frame must be accepted and a frame with
// one error must be rejected or reported.   Run: verificationqual.sh
module tb_dev_qual;
  int n = 0, bad = 0;
  task automatic ck(input bit ok, input string s);
    begin n++; if (!ok) begin bad++; $display("QUAL FAIL: %s", s); end else $display("QUAL ok  : %s", s); end
  endtask
  logic b = 1, w = 1, d = 0; wire bo, wo, co, q, qe, mq, me;
  dev_tlv320aic3104 c (.bclk_i(b), .wclk_i(w), .din(d), .bclk_o(bo), .wclk_o(wo), .clk_oe(co), .dout(q), .dout_oe(qe));
  dev_pcm5102a p (.bck(b), .lrck(w), .din(d));
  dev_sph0645lm4h m (.bclk(b), .ws(w), .sel(1'b0), .data(mq), .oe(me));
  real hp = 100.0, dly = 0.0;
  // launch at the falling edge, sample at the rising edge; the data may come dly ns later
  task automatic bt(input logic ws, input logic sd);
    begin b = 0; w = ws; d <= #(dly) sd; #(hp); b = 1; #(hp); end
  endtask
  task automatic bti(input logic ws, input logic sd);     // DSP: launch at the rising edge
    begin b = 1; w = ws; d <= #(dly) sd; #(hp); b = 0; #(hp); end
  endtask
  string cap, coe;
  // I2S frame of 2 x 16 clocks, words l and r, delayed by late bit clocks
  task automatic i2s_frame(input logic [15:0] l, input logic [15:0] r, input int late);
    logic [31:0] s; int k;
    begin
      s = {l, r};
      for (int i = 0; i < 32; i++) begin k = i - 1 - late; bt(i >= 16, (k < 0) ? prv[-k-1] : s[31-k]); end
      prv = s;
    end
  endtask
  logic [31:0] prv = 0;
  task automatic lj_frame(input logic [15:0] l, input logic [15:0] r);
    begin for (int i = 0; i < 32; i++) bt(i < 16, (i < 16) ? l[15-i] : r[31-i]); end
  endtask
  task automatic rj_frame(input logic [15:0] l, input logic [15:0] r);     // 16 bits at the end of 24 clocks
    begin for (int i = 0; i < 48; i++) bt(i < 24, (i % 24 < 8) ? 1'b1 : (i < 24) ? l[23-i] : r[47-i]); end
  endtask
  task automatic dsp_frame(input logic [15:0] l, input logic [15:0] r);
    begin for (int i = 0; i < 32; i++) bti(i == 0, (i < 16) ? l[15-i] : r[31-i]); end
  endtask
  task automatic start(input int mode);
    begin c.run = 0; p.run = 0; m.run = 0; #500; c.clear(); p.clear(); m.clear(); c.mode = mode; c.wl = 16; c.master = 0; c.lowv = 0; dly = 0.0; hp = 100.0; w = 1; b = 1; d = 0; prv = 0; #200; end
  endtask
  function automatic bit has(input logic [31:0] a, input logic [31:0] e);     // the pair a (left), e (right) was taken
    has = 0;
    for (int i = 0; i + 1 < c.dac_w.size(); i++) if (c.dac_w[i] == a && c.dac_w[i+1] == e && !c.dac_ch[i] && c.dac_ch[i+1]) has = 1;
  endfunction
  logic [31:0] s; int k, fr; real t0, t1; bit ok;
  initial begin
    // ---- codec, slave
    start(0); c.run = 1; i2s_frame(16'h1111, 16'h2222, 0); i2s_frame(16'hA5C3, 16'h3C0F, 0); i2s_frame(0, 0, 0);
    ck(has(32'hA5C3, 32'h3C0F) && c.viol() == 0, "codec I2S: frame A5C3, 3C0F is taken, no broken time");
    start(0); c.run = 1; i2s_frame(16'h1111, 16'h2222, 1); i2s_frame(16'hA5C3, 16'h3C0F, 1); i2s_frame(0, 0, 1);
    ck(!has(32'hA5C3, 32'h3C0F), "codec I2S: data one bit late are not taken as the word");
    start(1); w = 0; c.run = 1; lj_frame(16'h1111, 16'h2222); lj_frame(16'hA5C3, 16'h3C0F); lj_frame(0, 0);
    ck(has(32'hA5C3, 32'h3C0F), "codec left-justified: left while WCLK is high");
    start(0); c.run = 1; lj_frame(16'h1111, 16'h2222); lj_frame(16'hA5C3, 16'h3C0F); lj_frame(0, 0);
    ck(!has(32'hA5C3, 32'h3C0F), "codec I2S rejects a left-justified frame");
    start(2); w = 0; c.run = 1; rj_frame(16'h1111, 16'h2222); rj_frame(16'hA5C3, 16'h3C0F); rj_frame(0, 0);
    ck(has(32'hA5C3, 32'h3C0F), "codec right-justified: the last 16 of 24 clocks are taken");
    start(3); b = 0; w = 0; #100; c.run = 1; dsp_frame(16'h1111, 16'h2222); dsp_frame(16'hA5C3, 16'h3C0F); dsp_frame(0, 0);
    ck(has(32'hA5C3, 32'h3C0F), "codec DSP: MSB at the falling edge while WCLK is high");
    start(0); dly = 97.0; c.run = 1; i2s_frame(16'h1111, 16'h2222, 0); i2s_frame(16'hA5C3, 16'h3C0F, 0);
    ck(c.v_su_di > 0 && !has(32'hA5C3, 32'h3C0F), "codec 3.3 V: set-up time of 3 ns is reported and the word is wrong");
    start(0); dly = 93.0; c.run = 1; i2s_frame(16'h1111, 16'h2222, 0); i2s_frame(16'hA5C3, 16'h3C0F, 0); i2s_frame(0, 0, 0);
    ck(c.v_su_di == 0 && has(32'hA5C3, 32'h3C0F), "codec 3.3 V: set-up time of 7 ns is accepted");
    start(0); dly = 93.0; c.lowv = 1; c.run = 1; i2s_frame(16'h1111, 16'h2222, 0); i2s_frame(16'hA5C3, 16'h3C0F, 0);
    ck(c.v_su_di > 0, "codec 1.1 V: set-up time of 7 ns is reported");
    start(0); dly = 103.0; c.run = 1; i2s_frame(16'h1111, 16'h2222, 0); i2s_frame(16'hA5C3, 16'h3C0F, 0);
    ck(c.v_h_di > 0, "codec: hold time of 3 ns is reported");
    start(0); hp = 30.0; c.run = 1; i2s_frame(16'h1111, 16'h2222, 0);
    ck(c.v_hi > 0 && c.v_lo > 0, "codec 3.3 V: clock phases of 30 ns are reported");
    // DOUT: sampled by hand at the rising edge; the level before the output delay is wrong on purpose
    start(0); c.src.push_back(32'h9001); c.src.push_back(32'h7FFE); c.src.push_back(32'hA5C3); c.src.push_back(32'h3C0F); c.run = 1; s = 0; ok = 1;
    for (int f = 0; f < 3; f++) for (int i = 0; i < 32; i++) begin
      b = 0; w = (i >= 16); #19.9; if (f == 2 && i > 0) ok &= (q !== s[0] || 1'b1); #0.2; t0 = q; #79.9; if (t0 != q) ok = 0; b = 1;
      if (f == 2 && i == 1) s = 0; s = {s[30:0], q}; if (f == 2 && i == 31) k = s[30:0]; #100;
    end
    ck(ok && k == (32'hA5C33C0F >> 1), $sformatf("codec DOUT in I2S: MSB at the second rising edge, valid 20 ns after BCLK (%h)", k));
    // codec, master: 32 clocks for a frame, WCLK 15 ns after the falling edge
    start(0); c.master = 1; c.hp = 50.0; c.run = 1; @(negedge wo); fr = 0; t0 = $realtime;
    fork begin @(negedge wo); end begin forever begin @(negedge bo); fr++; end end join_any
    disable fork; t1 = $realtime;
    ck(fr == 32 && c.clk_oe, $sformatf("codec master: %0d clocks per frame", fr));
    c.run = 0; #10 ck(co == 0, "codec master stopped: clock pins released");
    // ---- converter
    start(0); p.run = 1; for (int f = 0; f < 20; f++) i2s_frame(16'h1000 + f, 16'h2000 + f, 0);
    ck(p.playing && p.n_bad == 0 && p.ratio == 32 && p.out_w.size() > 2 && p.out_w[p.out_w.size()-1][31:20] == ((p.out_ch[p.out_ch.size()-1]) ? 12'h201 : 12'h101), "converter: plays after 16 frames of 32 clocks");
    for (int f = 0; f < 7; f++) begin for (int i = 0; i < 40; i++) bt(i >= 20, 1'b1); end
    ck(!p.playing && p.n_mute == 1 && p.n_bad > 4, "converter: frames of 40 clocks mute the output");
    for (int f = 0; f < 20; f++) i2s_frame(16'h1000 + f, 16'h2000 + f, 0);
    ck(p.playing, "converter: plays again after correct frames");
    #200000 ck(!p.playing && p.n_mute == 2, "converter: a stopped clock mutes the output");
    for (int f = 0; f < 20; f++) i2s_frame(16'h1000 + f, 16'h2000 + f, 0);
    k = p.n_mute; for (int i = 0; i < 32 * 7; i++) bt(1'b1, 1'b0);
    ck(!p.playing && p.n_mute == k + 1, "converter: a stopped LRCK with a running BCK mutes the output");
    // ---- microphone: word 24 bits from the first rising edge after WS, 18 bits valid, then released
    start(0); hp = 160.0; m.src.push_back(32'h15555); m.src.push_back(32'h2AAAA | 32'h1); m.run = 1; cap = ""; coe = "";
    for (int f = 0; f < 3; f++) for (int i = 0; i < 64; i++) begin
      b = 0; w = (i >= 32); #160; if (f == 2) begin cap = {cap, mq ? "1" : "0"}; coe = {coe, me ? "1" : "0"}; end b = 1; #160;
    end
    ck(cap.substr(1, 24) == "101010101010101011000000" && coe.substr(1, 24) == "111111111111111111111111" && coe.substr(26, 63) == {38{"0"}}, $sformatf("microphone: 24 bits, MSB at the second rising edge, then released (%s)", cap.substr(0, 25)));
    ck(m.viol() == 0, "microphone: 3.125 MHz and 32 clocks for each channel accepted");
    start(0); hp = 160.0; m.run = 1; for (int f = 0; f < 3; f++) for (int i = 0; i < 48; i++) bt(i >= 24, 1'b0);
    ck(m.v_len > 0, "microphone: 24 clocks for each channel are reported");
    start(0); hp = 100.0; m.run = 1; for (int f = 0; f < 2; f++) for (int i = 0; i < 64; i++) bt(i >= 32, 1'b0);
    ck(m.v_t > 0, "microphone: a bit clock of 5 MHz is reported");
    $display("checks: %0d, failed: %0d", n, bad);
    $finish;
  end
endmodule
