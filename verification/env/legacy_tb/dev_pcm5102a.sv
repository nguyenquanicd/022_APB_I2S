`timescale 1ns/1ps
// Model of the audio serial interface of the TI PCM5102A converter (verification only).
// Written from the datasheet SLAS859C (May 2015) only: section 9.3.2 (formats and clock rates, figures 13 and 14)
// and 9.3.5.3 (3-wire mode with the internal PLL). Not a model of the manufacturer (model_register.json, DEV-02).
//   fmt : 0 I2S (left while LRCK is low), 1 left-justified (left while LRCK is high)
// The part takes 32, 48 or 64 bit clocks for each LRCK period. It plays after 16 valid LRCK periods, and it mutes when
// the relation between LRCK and BCK is wrong for more than 4 LRCK periods, also when the clocks stop.
// Not modeled: setup and hold times of the serial port (this revision of the datasheet gives none), SCK, analog path.
module dev_pcm5102a (input logic bck, input logic lrck, input logic din);
  bit fmt = 0, run = 0;
  logic [31:0] out_w [$];                             // played words, MSB at bit 31
  bit          out_ch [$];                            // 0 left, 1 right
  bit  playing = 0;
  int  n_mute = 0, n_bad = 0, n_period = 0, ratio = 0;
  logic lr_s = 0, eff_s = 0; bit seen = 0, synced = 0, ch = 0;
  int  pos = 0, cnt = 0, good = 0, bad = 0; logic [31:0] sh = 0;
  real t_per = 0.0, t_lr = 0.0, t_bck = 0.0;

  task automatic invalid(input int n);
    begin
      n_bad++; bad += n; good = 0;
      if (bad > 4 && playing) begin playing = 0; n_mute++; end
    end
  endtask
  always @(posedge bck) if (run) begin
    automatic logic eff = fmt ? lrck : lr_s;          // I2S: the word starts one clock after the change of LRCK
    t_bck = $realtime;
    // clock ratio, counted between two starts of the left channel; no LRCK for more than 4 periods is a clock error
    cnt++;
    if (playing && cnt > 5 * ratio) begin playing = 0; n_mute++; good = 0; n_period = 0; ratio = 0; end
    if (seen && (lrck !== lr_s) && (lrck === fmt)) begin
      if (n_period > 0) begin
        if ((cnt == 32 || cnt == 48 || cnt == 64) && (ratio == 0 || cnt == ratio)) begin
          good++; bad = 0; if (good >= 16) playing = 1;
        end else invalid(1);
        ratio = cnt;
      end
      n_period++; cnt = 0; t_per = $realtime - t_lr; t_lr = $realtime;
    end
    if (seen && eff !== eff_s) begin
      if (synced && playing) begin out_w.push_back(sh); out_ch.push_back(ch); end
      synced = 1; ch = fmt ? ~eff : eff; pos = 0; sh = 0;
    end
    if (pos < 32) sh[31 - pos] = din;
    pos++; eff_s = eff; lr_s = lrck; seen = 1;
  end
  // clocks that stop: more than 4 LRCK periods without a bit clock
  always #1000 if (run && playing && t_per > 0.0 && $realtime - t_bck > 4.0 * t_per) begin playing = 0; n_mute++; good = 0; n_period = 0; ratio = 0; end
  task automatic clear();
    begin
      out_w.delete(); out_ch.delete(); playing = 0; n_mute = 0; n_bad = 0; n_period = 0; ratio = 0; seen = 0; synced = 0;
      pos = 0; cnt = 0; good = 0; bad = 0; t_per = 0.0;
    end
  endtask
endmodule
