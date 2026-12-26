`timescale 1ns/1ps
// Qualification of the verification models i2s_dev (MDL-01) and lpbk_predict (MDL-02) without the design.
// The bit patterns are written by hand from REF-006 (I2S: frame sync low = left, most significant bit one bit clock
// after the change) and from the format table of the specification. Known-good patterns must be accepted, patterns with
// one error must be rejected.   Run: verificationqual.sh
module tb_i2s_dev_qual;
  logic bclk = 1'b0, ws = 1'b1, sd = 1'b0, clk = 1'b0, oe = 1'b1;
  logic mb, mw; logic [3:0] md;
  int n = 0, bad = 0;
  i2s_dev #(.LINES(1), .TM_PS(10000)) dev (.clk_m(clk), .dut_sd({3'b0, sd}), .dut_sd_oe(oe), .dut_bclk(bclk),
    .dut_bclk_oe(1'b1), .dut_ws(ws), .dut_ws_oe(1'b1), .bclk_out(mb), .ws_out(mw), .sd_out(md));
  `include "i2s_lpbk_model.svh"
  task automatic ck(input bit ok, input string s);
    begin n++; if (!ok) begin bad++; $display("QUAL FAIL: %s", s); end else $display("QUAL ok  : %s", s); end
  endtask
  // one bit of a hand-written pattern: launch edge (falling), then sample edge (rising)
  task automatic bitp(input logic w, input logic d);
    begin #20 bclk = 1'b0; ws = w; sd = d; #20 bclk = 1'b1; end
  endtask
  task automatic start(input int fmt);
    begin
      dev.run = 0; dev.master = 0; #100 dev.reset_tracker(); dev.clear_results();
      for (int i = 1; i <= 8; i++) begin dev.hit[i] = 0; dev.bad[i] = 0; end
      dev.fmt = fmt; dev.nslot = 2; dev.slot_w = 8; dev.data_w = 8; dev.bpol = 0; dev.mask = 32'h3; dev.div = 2;
      dev.cap_en = 1; dev.src_en = 0; dev.chk_en = 1; dev.run = 1;
    end
  endtask
  // drive bits MSB first; the strings give frame sync and data of every bit clock
  task automatic drive(input string w, input string d);
    begin for (int i = 0; i < w.len(); i++) bitp(w[i] == "1", d[i] == "1"); #50; end
  endtask
  logic [31:0] q1 [$], q2 [$]; string sb, sw; int ed;
  initial begin
    // 1 I2S, A5 left and 3C right: frame sync changes one bit before the MSB
    start(1); drive("1100000000111111110", "0001010010100111100");
    ck(dev.cap_val.size() == 2 && dev.cap_val[0] == 32'hA5 && dev.cap_val[1] == 32'h3C && dev.cap_slot[0] == 0 && dev.cap_slot[1] == 1, "I2S frame A5, 3C is captured");
    ck(dev.bad[2] == 0 && dev.hit[2] > 0, "I2S frame sync pattern is accepted");
    // 2 the same data one bit late (left-justified data in an I2S frame) must not give the words
    start(1); drive("1100000000111111110", "0010100101001111000");
    ck(!(dev.cap_val.size() == 2 && dev.cap_val[0] == 32'hA5 && dev.cap_val[1] == 32'h3C), "data that is shifted by one bit is rejected");
    // 3 a frame sync that returns two bits early must be reported (three ASSERT FAIL lines may follow, on purpose)
    start(1); $display("-- expected ASSERT FAIL lines of the next pattern:"); drive("1100000011111111110", "0001010010100111100");
    ck(dev.bad[2] > 0, "short frame sync is rejected (SER-02)");
    // 4 left-justified: no delay
    start(2); drive("110000000011111111", "001010010100111100");
    ck(dev.cap_val.size() == 2 && dev.cap_val[0] == 32'hA5 && dev.cap_val[1] == 32'h3C, "left-justified frame A5, 3C is captured");
    // 5 PCM long: active high for one slot, no delay
    start(4); drive("001111111100000000", "001010010100111100");
    ck(dev.cap_val.size() == 2 && dev.cap_val[0] == 32'hA5 && dev.cap_val[1] == 32'h3C, "PCM long frame A5, 3C is captured");
    // 6 PCM short: one bit clock active high, one bit before the MSB
    start(3); drive("0010000000000000001", "0001010010100111100");
    ck(dev.cap_val.size() == 2 && dev.cap_val[0] == 32'hA5 && dev.cap_val[1] == 32'h3C, "PCM short frame A5, 3C is captured");
    // 7 the model as master and source: sampled by hand on the rising edge
    start(1); dev.cap_en = 0; dev.src_en = 1; dev.src_q.push_back(32'hA5); dev.src_q.push_back(32'h3C); dev.hp_ps = 20000;
    dev.master = 1; sb = ""; sw = "";
    for (int i = 0; i < 17; i++) begin @(posedge mb); #1 sb = {sb, md[0] ? "1" : "0"}; sw = {sw, mw ? "1" : "0"}; end
    ck(sw == "00000000111111110" && sb.substr(1, 16) == "1010010100111100", $sformatf("model as I2S master sends A5, 3C (ws %s sd %s)", sw, sb));
    dev.run = 0;
    // 8 predictor: known answers calculated by hand
    q1 = {32'hABCD, 32'h1234}; lpbk_predict(q1, q2, 2, 16, 16, 16, 32'h3, 32'h3, 1);
    ck(q2.size() == 2 && q2[0] == 32'hABCD && q2[1] == 32'h1234, "predictor: equal widths");
    lpbk_predict(q1, q2, 2, 16, 16, 12, 32'h3, 32'h3, 1);
    ck(q2.size() == 2 && q2[0] == 32'hABC && q2[1] == 32'h123, "predictor: receive width 12 keeps the upper bits");
    q1 = {32'hABC, 32'h123}; lpbk_predict(q1, q2, 2, 16, 12, 16, 32'h3, 32'h3, 1);
    ck(q2.size() == 2 && q2[0] == 32'hABC0 && q2[1] == 32'h1230, "predictor: zeros after the transmit width");
    q1 = {32'h11, 32'h22, 32'h33}; lpbk_predict(q1, q2, 4, 8, 8, 8, 32'hB, 32'hE, 1);
    ck(q2.size() == 3 && q2[0] == 32'h22 && q2[1] == 32'h0 && q2[2] == 32'h33, "predictor: slot masks");
    $display("QUAL checks: %0d, failed: %0d", n, bad);
    $finish;
  end
endmodule
