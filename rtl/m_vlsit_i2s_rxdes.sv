/*
 * Project      : VLSIT APB I2S Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-20
 * Description  : Receive deserializer, master clock domain. The serial inputs are synchronized to
 *                the master clock; at each sample tick of an enabled slot a bit is shifted into the
 *                shift register of every line. When the last data bit of the slot is in, the word
 *                is aligned (right or left) and pushed into the FIFO of every line, one word per
 *                line. With packing two samples share one word: the first goes to the low half and
 *                the word is pushed with the second one. Bits after the data width are ignored. A
 *                full FIFO on any line drops the whole slot and raises the overrun pulse, so the
 *                lines stay in lockstep. The push is registered: the word and the push strobe are
 *                flops, and the full flag is checked in the cycle of the push. Nothing is stored in
 *                a skipped frame and on a disabled line. In mono only the first enabled slot of a
 *                frame is stored. The upper bits of a right aligned sample can repeat the sign bit.
 *                In loopback the serial data come from the transmitter through a delay that matches
 *                the input synchronizers. The silence detector counts frames of zero samples.
 * Decisions    : DEC-002, ASM-020, ASM-021, REQ-FUNC-003, REQ-FUNC-009..REQ-FUNC-015, OP-004,
 *                OP-008
 */
`timescale 1ns/1ps

module m_vlsit_i2s_rxdes #(
  // Parameter Description: number of data lines of the unit.
  // Parameter values: 1 to 4; default is 1.
  // Parameter unit: count
  parameter logic [31:0] PARA_I2S_LINES = 1,
  // Parameter Description: 16-bit packing built in.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_I2S_PACK_EN = 1,
  // Parameter Description: synchronizer stages of the serial inputs (cell type of the library
  // synchronizer).
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_I2S_SYNC_DEPTH = 2,
  // Parameter Description: sign extension and silence detection built in.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_I2S_AUD_EN = 1,
  // Parameter Description: internal loopback built in.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_I2S_LPBK_EN = 1,
  localparam logic [31:0] LPARA_WORD_W  = 32'd32,
  localparam logic [31:0] LPARA_HALF_W  = 32'd16,
  localparam logic [31:0] LPARA_CELL_RN = 32'd0,
  localparam logic [31:0] LPARA_WORD_6 = 32'd32,
  localparam logic [31:0] LPARA_HALF_6 = 32'd16
) (
  // Clock and reset
  input  wire                                    i_clk_mclk,
  input  wire                                    i_rst_n_mclk,

  // Serial inputs (asynchronous)
  input  wire  [PARA_I2S_LINES-1:0]              i_sdi,

  // Loopback data of the transmitter (master clock domain) and its selection
  input  wire  [PARA_I2S_LINES-1:0]              i_lpbk_sd,
  input  wire                                    i_lpbk,

  // Sample context and configuration from the frame engine
  input  wire                                    i_tick_s,
  input  wire                                    i_smp_active,
  input  wire                                    i_smp_slot_en,
  input  wire                                    i_smp_bit_vld,
  input  wire                                    i_smp_last,
  input  wire                                    i_smp_pack_hi,
  input  wire                                    i_smp_rep,
  input  wire                                    i_smp_first,
  input  wire                                    i_smp_end,
  input  wire                                    i_skip,
  input  wire                                    i_starve,
  input  wire                                    i_on,
  input  wire  [5:0]                             i_data_w,
  input  wire                                    i_align,
  input  wire                                    i_pack,
  input  wire                                    i_sext,
  input  wire  [PARA_I2S_LINES-1:0]              i_line,
  input  wire  [15:0]                            i_sil,

  // Receive FIFO write side and the overrun pulse
  input  wire  [PARA_I2S_LINES-1:0]              i_wr_full,
  output logic [PARA_I2S_LINES-1:0]              o_wr_en,
  output logic [PARA_I2S_LINES*LPARA_WORD_W-1:0] o_wr_data,
  output logic                                   o_ovr,
  output logic                                   o_ovr_q,

  // Silence pulse: the programmed number of zero frames was reached
  output logic                                   o_sil_q
);

  // Internal signal declarations
  logic [PARA_I2S_LINES-1:0] w_sdi_s;
  logic [PARA_I2S_LINES-1:0] w_sd;
  logic w_full_any;
  logic w_sext;
  logic [4:0] w_sign_idx;
  logic reg_nz;
  logic w_nz;
  logic [15:0] reg_sil_cnt;
  logic reg_sil_lat;
  logic w_sil_hit;
  logic reg_sil_q;
  logic w_pk;
  logic w_take;
  logic w_shift;
  logic w_push_ev;
  logic reg_push;
  logic reg_ovr_q;
  logic [5:0] w_shift_full;
  logic [5:0] w_shift_half;
  logic [LPARA_WORD_W-1:0] w_mask_full;
  logic [LPARA_HALF_W-1:0] w_mask_half;

  // Packing is active when it is built in and selected.
  assign w_pk = (PARA_I2S_PACK_EN != 32'd0) & i_pack;

  // A sample bit is taken at a sample tick of an enabled slot of a running frame, inside the data
  // width. The last data bit completes the sample.
  assign w_shift = i_tick_s & i_smp_active & i_smp_slot_en & i_smp_bit_vld;
  assign w_take  = w_shift & i_smp_last;

  // A word is pushed when a sample completes and, with packing, it is the second half. A skipped
  // frame, a repeated mono slot and a unit without an enabled line push nothing.
  assign w_push_ev = w_take & (~w_pk | i_smp_pack_hi) & ~i_smp_rep & ~i_skip & (|i_line);

  // Alignment shifts and the masks of the valid bits (data width 8 to 32; with packing 8 to 16).
  assign w_shift_full = LPARA_WORD_6[5:0] - i_data_w;
  assign w_shift_half = (i_data_w > LPARA_HALF_6[5:0]) ? 6'd0 : (LPARA_HALF_6[5:0] - i_data_w);
  assign w_mask_full  = ({LPARA_WORD_W{1'b1}}) >> w_shift_full;
  assign w_mask_half  = ({LPARA_HALF_W{1'b1}}) >> w_shift_half;

  // Sign extension of right aligned samples: position of the sign bit in the shift register.
  assign w_sext     = (PARA_I2S_AUD_EN != 32'd0) & i_sext;
  assign w_sign_idx = i_data_w[4:0] - 5'd1;

  // Push strobe flop: control state, asynchronously reset to 0.
  always_ff @(posedge i_clk_mclk, negedge i_rst_n_mclk) begin : p_ff_push
    if (!i_rst_n_mclk)
      reg_push <= 1'b0;
    else
      reg_push <= w_push_ev;
  end

  // Write enable of all enabled lines in the cycle after the push event, if none of them is full;
  // otherwise the whole slot is dropped and the overrun pulse is raised (lockstep of the lines).
  assign w_full_any = |(i_wr_full & i_line);
  assign o_wr_en = {PARA_I2S_LINES{reg_push & ~w_full_any}} & i_line;
  assign o_ovr   = reg_push & w_full_any;

  // Registered overrun pulse for the event crossing: launched from a flop (CDC-004). The first
  // skipped frame of an episode is an overrun too.
  always_ff @(posedge i_clk_mclk, negedge i_rst_n_mclk) begin : p_ff_ovr_q
    if (!i_rst_n_mclk)
      reg_ovr_q <= 1'b0;
    else
      reg_ovr_q <= o_ovr | i_starve;
  end

  // Output mapping of the registered overrun pulse.
  assign o_ovr_q = reg_ovr_q;

  // Silence detector: a frame is silent when no data bit of an enabled slot was 1 on an enabled
  // line. The last bit of the frame closes it; skipped frames count too, because the detector looks
  // at the line and not at the FIFO.
  assign w_nz      = (reg_nz & ~i_smp_first) | (w_shift & (|(w_sd & i_line)));
  assign w_sil_hit = i_tick_s & i_smp_active & i_smp_end & ~w_nz & ~reg_sil_lat &
                     (i_sil != 16'd0) & ((reg_sil_cnt + 16'd1) == i_sil) &
                     (PARA_I2S_AUD_EN != 32'd0);

  // Silence state (control state, reset to 0, cleared while the unit is off): a 1 seen in the
  // frame, the count of silent frames, the latch that keeps one episode to one pulse, and the
  // pulse.
  always_ff @(posedge i_clk_mclk, negedge i_rst_n_mclk) begin : p_ff_sil
    if (!i_rst_n_mclk) begin
      reg_nz      <= 1'b0;
      reg_sil_cnt <= 16'd0;
      reg_sil_lat <= 1'b0;
      reg_sil_q   <= 1'b0;
    end else if (!i_on) begin
      reg_nz      <= 1'b0;
      reg_sil_cnt <= 16'd0;
      reg_sil_lat <= 1'b0;
      reg_sil_q   <= 1'b0;
    end else begin
      reg_sil_q <= w_sil_hit;
      if (i_tick_s && i_smp_active) begin
        reg_nz <= w_nz;
        if (w_nz) begin
          reg_sil_cnt <= 16'd0;
          reg_sil_lat <= 1'b0;
        end else if (i_smp_end && !reg_sil_lat) begin
          reg_sil_cnt <= reg_sil_cnt + 16'd1;
          reg_sil_lat <= w_sil_hit;
        end
      end
    end
  end

  // Output mapping of the silence pulse.
  assign o_sil_q = reg_sil_q;

  // One lane per data line: input synchronizer, shift register, word assembly.
  for (genvar gen_line_idx = 0; gen_line_idx < PARA_I2S_LINES; gen_line_idx++) begin : gen_line
    logic [LPARA_WORD_W-1:0] reg_sh;
    logic [LPARA_WORD_W-1:0] w_sh_nxt;
    logic [LPARA_HALF_W-1:0] reg_half;
    logic [LPARA_HALF_W-1:0] w_half;
    logic [LPARA_WORD_W-1:0] w_word;
    logic [LPARA_WORD_W-1:0] reg_wr_word;
    logic [LPARA_WORD_W-1:0] w_fill;

    // Synchronizer of the serial input, reset to 0.
    m_vlsit_afifo_cell_sync #(
      .PARA_AFIFO_CELL_RST_VAL (LPARA_CELL_RN),
      .PARA_AFIFO_CELL_TYPE    (PARA_I2S_SYNC_DEPTH)
    ) u_sync_sdi (
      .i_clk_dst   (i_clk_mclk),
      .i_rst_n_dst (i_rst_n_mclk),
      .i_d         (i_sdi[gen_line_idx]),
      .o_q         (w_sdi_s[gen_line_idx])
    );

    // Serial data source: the synchronized pin, or in loopback the transmit data delayed by the
    // depth of the synchronizer, like the shared clock that the transmitter gives.
    if (PARA_I2S_LPBK_EN != 32'd0) begin : gen_lpbk
      logic [PARA_I2S_SYNC_DEPTH-1:0] reg_lpbk_pipe;
      always_ff @(posedge i_clk_mclk, negedge i_rst_n_mclk) begin : p_ff_lpbk
        if (!i_rst_n_mclk)
          reg_lpbk_pipe <= '0;
        else
          reg_lpbk_pipe <= {reg_lpbk_pipe[PARA_I2S_SYNC_DEPTH-2:0], i_lpbk_sd[gen_line_idx]};
      end
      assign w_sd[gen_line_idx] = i_lpbk ? reg_lpbk_pipe[PARA_I2S_SYNC_DEPTH-1]
                                         : w_sdi_s[gen_line_idx];
    end else begin : gen_no_lpbk
      // Without loopback the data come from the pin.
      assign w_sd[gen_line_idx] = w_sdi_s[gen_line_idx];
    end

    // Shift register value with the new bit at the least significant end, and the sign fill of the
    // unused upper bits.
    assign w_sh_nxt = {reg_sh[LPARA_WORD_W-2:0], w_sd[gen_line_idx]};
    assign w_fill   = {LPARA_WORD_W{w_sext & w_sh_nxt[w_sign_idx]}};

    // A 16-bit sample with packing: right aligned in the low bits, or left aligned in the half.
    assign w_half = i_align ? ((w_sh_nxt[LPARA_HALF_W-1:0] << w_shift_half) & {LPARA_HALF_W{1'b1}})
                            : ((w_sh_nxt[LPARA_HALF_W-1:0] & w_mask_half) |
                               (w_fill[LPARA_HALF_W-1:0] & ~w_mask_half));

    // The word to push: the packed pair, or the aligned sample.
    assign w_word = w_pk ? {w_half, reg_half}
                         : (i_align ? (w_sh_nxt << w_shift_full)
                                    : ((w_sh_nxt & w_mask_full) | (w_fill & ~w_mask_full)));

    // Shift register, first half sample and word to write: payload state without reset; the
    // push strobe says when the word is valid.
    always_ff @(posedge i_clk_mclk) begin : p_ff_data
      if (w_shift)
        reg_sh <= w_sh_nxt;
      if (w_take & ~i_smp_pack_hi)
        reg_half <= w_half;
      if (w_push_ev)
        reg_wr_word <= w_word;
    end

    // Output mapping of the word of this line.
    assign o_wr_data[gen_line_idx*LPARA_WORD_W +: LPARA_WORD_W] = reg_wr_word;
  end

endmodule
