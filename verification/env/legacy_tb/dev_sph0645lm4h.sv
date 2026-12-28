`timescale 1ns/1ps
// Model of the serial interface of the Knowles SPH0645LM4H-B I2S microphone (verification only).
// Written from the datasheet SPH0645LM4H-B Rev B only: table and figure 2 (timing), figure 7 (frame), interface
// description. Not a model of the manufacturer (model_register.json, DEV-03).
// The part is always a slave. DATA changes after the RISING edge of the bit clock and holds only 7 ns after the next
// one, which is the edge at which an I2S receiver samples. 24 bits, 18 valid, released for the rest of the half frame
// and while WS selects the other channel. WS has to be 64 bit clocks long.
// Not modeled: sleep mode below 900 kHz, power-up time of 50 ms, acoustic path.
module dev_sph0645lm4h (input logic bclk, input logic ws, input logic sel, output logic data, output logic oe);
  localparam real T_MIN = 244.14, T_MAX = 488.28, T_W = 85.45, T_WS = 85.45, T_DC = 65.92, T_HTR = 7.0;
  bit run = 0;
  logic [31:0] src [$], sent [$];                     // 18-bit samples; sent: 24-bit words on the line
  int v_t = 0, v_w = 0, v_ws = 0, v_len = 0, n_frames = 0;
  logic ws_s = 0, bit_n = 0, on_n = 0; bit seen = 0, act = 0; int pos = 1000000, len = 0;
  logic [23:0] cur = 0;
  real t_r = 0.0, t_e = 0.0, t_wsc = 0.0;
  always @(ws) begin
    if (run && seen && $realtime - t_r < T_WS) v_ws++;
    t_wsc = $realtime;
  end
  always @(bclk) if (run) begin
    automatic real now = $realtime;
    if (t_e != 0.0 && now - t_e < T_W) v_w++;
    t_e = now;
    if (bclk === 1'b1) begin
      if (t_r != 0.0 && (now - t_r < T_MIN - 0.01 || now - t_r > T_MAX + 0.01)) v_t++;
      if (seen && now - t_wsc < T_WS) v_ws++;
      t_r = now;
      if (seen && ws !== ws_s) begin
        if (pos < 1000000 && pos != 31) v_len++;
        pos = 0; act = (ws === sel);
        if (act) begin cur = {(src.size() > 0) ? src.pop_front() : 32'h0} << 6; sent.push_back({8'h0, cur}); n_frames++; end
      end else if (pos < 1000000) pos++;
      ws_s = ws; seen = 1;
      on_n  = act && (pos < 24);
      bit_n = on_n ? cur[23 - pos] : 1'b0;
      go <= #(T_HTR) ~go;
    end
  end
  logic go = 0;
  // from the end of the hold time to the data delay the level is not valid
  always @(go) begin
    if (on_n) begin data = ~bit_n; oe = 1'b1; #(T_DC - T_HTR) data = bit_n; end
    else begin oe = 1'b0; data = 1'b0; end
  end
  initial begin data = 1'b0; oe = 1'b0; end
  task automatic clear();
    begin src.delete(); sent.delete(); v_t = 0; v_w = 0; v_ws = 0; v_len = 0; n_frames = 0; seen = 0; act = 0; pos = 1000000; t_r = 0.0; t_e = 0.0; end
  endtask
  function automatic int viol(); return v_t + v_w + v_ws + v_len; endfunction
endmodule
