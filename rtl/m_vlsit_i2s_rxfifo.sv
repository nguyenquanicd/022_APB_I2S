/*
 * Project      : VLSIT APB I2S Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-20
 * Description  : Receive FIFO of all data lines. One library asynchronous Gray FIFO per line,
 *                written in the master clock domain (one word per line at each enabled slot) and
 *                read in the APB clock domain (one word per register read, in line order). The
 *                library FIFO exposes no occupancy, so this module counts the pushed slots (master
 *                domain, sent as a Gray-coded count through a synchronizer) and the popped words
 *                (APB domain): the level is the pushed words minus the popped words. After a flush
 *                the pop count is set to the synchronized push count, so the level is 0. A flush
 *                pulse of the master domain resets the pointers of all lines through the software
 *                reset of the library FIFO; o_flush_done pulses in the APB domain through an event
 *                synchronizer when the reset has finished. The read enable is one-hot; an accepted
 *                read takes its word out of the FIFO one APB cycle later (DEC-035). The enabled
 *                lines are written together, so they stay in lockstep. A disabled line stores no
 *                words and is not looked at.
 * Decisions    : DEC-002, DEC-008, DEC-014, DEC-015, DEC-035, ASM-015, REQ-FUNC-013,
 *                REQ-FUNC-030, MEM-002
 */
`timescale 1ns/1ps

module m_vlsit_i2s_rxfifo #(
  // Parameter Description: number of data lines of the unit, one FIFO per line.
  // Parameter values: 1 to 4; default is 1.
  // Parameter unit: count
  parameter logic [31:0] PARA_I2S_LINES = 1,
  // Parameter Description: words of each line FIFO.
  // Parameter values: power of 2 from 2 to 256; default is 16.
  // Parameter unit: count
  parameter logic [31:0] PARA_I2S_FIFO_DEPTH = 16,
  // Parameter Description: synchronizer stages of the pointer and count crossings.
  // Parameter values: 2 or 3; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_I2S_SYNC_DEPTH = 2,
  localparam logic [31:0] LPARA_PTR_W = $clog2(PARA_I2S_FIFO_DEPTH) + 32'd1,
  localparam logic [31:0] LPARA_CNT_W = 32'd12,
  localparam logic [31:0] LPARA_LEV_W = $clog2(PARA_I2S_LINES * PARA_I2S_FIFO_DEPTH) + 32'd2,
  localparam logic [31:0] LPARA_WORD_W = 32'd32,
  localparam logic [31:0] LPARA_NLINE_W = 32'd3,
  localparam logic [31:0] LPARA_SYNC_TYPE = 32'd2
) (
  // Master clock domain: write side
  input  wire                                    i_clk_mclk,
  input  wire                                    i_rst_n_mclk,
  input  wire  [PARA_I2S_LINES-1:0]              i_wr_en,
  input  wire  [PARA_I2S_LINES*LPARA_WORD_W-1:0] i_wr_data,
  input  wire                                    i_flush,
  input  wire  [5:0]                             i_words_pf,
  input  wire  [PARA_I2S_LINES-1:0]              i_line_mclk,
  output logic [PARA_I2S_LINES-1:0]              o_wr_full,
  output logic                                   o_wr_room,

  // APB clock domain: read side
  input  wire                                    i_clk_apb,
  input  wire                                    i_rst_n_apb,
  input  wire  [PARA_I2S_LINES-1:0]              i_rd_en,
  output logic [PARA_I2S_LINES*LPARA_WORD_W-1:0] o_rd_data,
  output logic [PARA_I2S_LINES-1:0]              o_rd_empty,
  output logic                                   o_flush_done,
  output logic [LPARA_CNT_W-1:0]                 o_level,
  input  wire  [LPARA_NLINE_W-1:0]               i_nline_apb
);

  // Internal signal declarations
  logic reg_rst_n_sw;
  logic [PARA_I2S_LINES-1:0] w_busy;
  logic w_busy_any;
  logic reg_busy_d;
  logic w_busy_fall;
  logic [PARA_I2S_LINES-1:0] w_full_thr;
  logic [LPARA_PTR_W-1:0] w_full_thr_val;

  logic [LPARA_LEV_W-1:0] reg_pcnt;
  logic [LPARA_LEV_W-1:0] w_pcnt_nxt;
  logic [LPARA_LEV_W-1:0] reg_pgray;
  logic [LPARA_LEV_W-1:0] w_pgray_nxt;
  logic [LPARA_LEV_W-1:0] w_pgray_s;
  logic [LPARA_LEV_W-1:0] w_pbin_s;
  logic [LPARA_LEV_W-1:0] reg_pbin;
  logic [LPARA_LEV_W-1:0] w_push_words;
  logic [LPARA_LEV_W-1:0] reg_push_words;
  logic [LPARA_LEV_W-1:0] w_level_keep;
  logic [LPARA_LEV_W-1:0] w_level_pop;
  logic [LPARA_LEV_W-1:0] w_level_nxt;
  logic [LPARA_LEV_W-1:0] reg_level;
  logic w_push_acc;

  logic [LPARA_LEV_W-1:0] reg_rcnt;
  logic [LPARA_LEV_W-1:0] w_rcnt_nxt;
  logic [LPARA_LEV_W-1:0] reg_rcnt_inc;
  logic [LPARA_LEV_W-1:0] w_rcnt_inc_nxt;
  logic [PARA_I2S_LINES-1:0] reg_rd_en;
  logic w_rd_acc;
  logic w_flush_done_apb;
  logic reg_flush_done_d;

  // Software reset of the line FIFOs: a registered active-low pulse, one cycle low per flush.
  always_ff @(posedge i_clk_mclk, negedge i_rst_n_mclk) begin : p_ff_rst_n_sw
    if (!i_rst_n_mclk)
      reg_rst_n_sw <= 1'b1;
    else
      reg_rst_n_sw <= ~i_flush;
  end

  // Flush busy of all lines (master domain) and its falling edge: the write pointers are
  // released when the busy flag falls.
  assign w_busy_any  = |w_busy;
  assign w_busy_fall = reg_busy_d & ~w_busy_any;

  // Busy delay flop for the falling-edge detector, asynchronously reset to 0.
  always_ff @(posedge i_clk_mclk, negedge i_rst_n_mclk) begin : p_ff_busy_d
    if (!i_rst_n_mclk)
      reg_busy_d <= 1'b0;
    else
      reg_busy_d <= w_busy_any;
  end

  // Accepted slot push: the enabled lines are written together and none of them is full (the
  // deserializer checks this).
  assign w_push_acc = |(i_wr_en & ~o_wr_full);

  // Push count and its Gray code (master domain): one count per pushed slot of all lines.
  assign w_pcnt_nxt  = w_push_acc ? (reg_pcnt + 1'b1) : reg_pcnt;
  assign w_pgray_nxt = w_pcnt_nxt ^ (w_pcnt_nxt >> 1);

  // Push count flop: control state, asynchronously reset to 0.
  always_ff @(posedge i_clk_mclk, negedge i_rst_n_mclk) begin : p_ff_pcnt
    if (!i_rst_n_mclk)
      reg_pcnt <= '0;
    else
      reg_pcnt <= w_pcnt_nxt;
  end

  // Gray push count flop: launch register of the count crossing, changes one bit per push.
  always_ff @(posedge i_clk_mclk, negedge i_rst_n_mclk) begin : p_ff_pgray
    if (!i_rst_n_mclk)
      reg_pgray <= '0;
    else
      reg_pgray <= w_pgray_nxt;
  end

  // Crossing of the Gray push count to the APB domain, reset to the Gray value 0.
  m_vlsit_afifo_sync #(
    .PARA_AFIFO_SYNC_W       (LPARA_LEV_W),
    .PARA_AFIFO_SYNC_RST_VAL (32'd0),
    .PARA_AFIFO_CELL_TYPE    (PARA_I2S_SYNC_DEPTH)
  ) u_sync_pgray (
    .i_clk_dst   (i_clk_apb),
    .i_rst_n_dst (i_rst_n_apb),
    .i_data      (reg_pgray),
    .o_data      (w_pgray_s)
  );

  // Gray to binary conversion of the synchronized push count: bit i is the XOR of Gray bits i up.
  always_comb begin : p_com_pbin_s
    w_pbin_s = '0;
    for (int idx = 0; idx < LPARA_LEV_W; idx++) begin
      w_pbin_s[idx] = ^(w_pgray_s >> idx);
    end
  end

  // Binary push count flop: cuts the path from the Gray conversion to the multiplication
  // (DEC-035). Control state, asynchronously reset to 0.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_pbin
    if (!i_rst_n_apb)
      reg_pbin <= '0;
    else
      reg_pbin <= w_pbin_s;
  end

  // Words pushed so far: the push count times the number of enabled lines, truncated to the count
  // width.
  assign w_push_words = LPARA_LEV_W'(i_nline_apb * reg_pbin);

  // Pushed words flop: cuts the path from the count crossing to the level (DEC-033). Control state,
  // asynchronously reset to 0.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_push_words
    if (!i_rst_n_apb)
      reg_push_words <= '0;
    else
      reg_push_words <= w_push_words;
  end

  // Accepted read flop: a line is read and it is not empty (the library empty flag includes the
  // software reset block). The word leaves the FIFO in the next cycle, which cuts the path from the
  // register address to the word selection (DEC-035). The empty flag must be part of the flop: a
  // word that arrives in between would be lost, because software has already read 0. Two reads are
  // at least 3 cycles apart, so the flag is up to date for the next read. Reset to 0.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_rd_en
    if (!i_rst_n_apb)
      reg_rd_en <= '0;
    else
      reg_rd_en <= i_rd_en & ~o_rd_empty;
  end

  // Pop of this cycle. The read enable is one-hot.
  assign w_rd_acc = |reg_rd_en;

  // Next pop count: counts accepted reads; one APB cycle after the flush-done pulse it is set to
  // the pushed words, so the level is 0 (the push count is stable by then).
  always_comb begin : p_com_rcnt_nxt
    w_rcnt_nxt     = reg_rcnt;
    w_rcnt_inc_nxt = reg_rcnt_inc;
    if (reg_flush_done_d) begin
      w_rcnt_nxt     = reg_push_words;
      w_rcnt_inc_nxt = reg_push_words + 1'b1;
    end else if (w_rd_acc) begin
      w_rcnt_nxt     = reg_rcnt_inc;
      w_rcnt_inc_nxt = reg_rcnt_inc + 1'b1;
    end
  end

  // Pop count flop and the flop of the count plus one, which keeps the increment out of the level
  // path (DEC-033). Control state, asynchronously reset to 0 and 1.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_rcnt
    if (!i_rst_n_apb) begin
      reg_rcnt     <= '0;
      reg_rcnt_inc <= LPARA_LEV_W'(1'b1);
    end else begin
      reg_rcnt     <= w_rcnt_nxt;
      reg_rcnt_inc <= w_rcnt_inc_nxt;
    end
  end

  // Delayed flush-done pulse that triggers the re-baseline, asynchronously reset to 0.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_flush_done_d
    if (!i_rst_n_apb)
      reg_flush_done_d <= 1'b0;
    else
      reg_flush_done_d <= w_flush_done_apb;
  end

  // Both possible levels are calculated at the same time and the pop selects one (DEC-035).
  assign w_level_keep = reg_push_words - reg_rcnt;
  assign w_level_pop  = reg_push_words - reg_rcnt_inc;

  // Next level in words: pushed words minus popped words, with the pop of this cycle included; the
  // register logic adds the accepted read that is still pending to its conditions, so they are
  // never late for a read (DEC-033, DEC-035); 0 when the count is rebased after a flush.
  always_comb begin : p_com_level_nxt
    w_level_nxt = w_level_keep;
    if (reg_flush_done_d)
      w_level_nxt = '0;
    else if (w_rd_acc)
      w_level_nxt = w_level_pop;
  end

  // Level flop: control state, asynchronously reset to 0.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_level
    if (!i_rst_n_apb)
      reg_level <= '0;
    else
      reg_level <= w_level_nxt;
  end

  // Output mapping of the level. A word can be read before its count has arrived here: the level is
  // then negative for a moment (top bit 1) and reads 0.
  assign o_level = reg_level[LPARA_LEV_W-1] ? '0 : LPARA_CNT_W'(reg_level);

  // Flush done pulse in the APB domain: it is sent one cycle later than the internal pulse so the
  // register logic sees the empty FIFO after the count is rebased.
  assign o_flush_done = reg_flush_done_d;

  // Event crossing of the flush-done pulse from the master domain to the APB domain.
  m_vlsit_event_sync #(
    .PARA_EVENT_SYNC_W         (32'd1),
    .PARA_EVENT_SYNC_CELL_TYPE (LPARA_SYNC_TYPE)
  ) u_event_done (
    .i_clk_src   (i_clk_mclk),
    .i_rst_n_src (i_rst_n_mclk),
    .i_clk_dst   (i_clk_apb),
    .i_rst_n_dst (i_rst_n_apb),
    .i_event_src (w_busy_fall),
    .o_event_dst (w_flush_done_apb)
  );

  // Threshold of the room check: the occupancy of a line at or above depth - words_pf + 1 means
  // that a whole frame does not fit. A frame larger than the FIFO has room when the FIFO is empty.
  assign w_full_thr_val = ({26'd0, i_words_pf} > PARA_I2S_FIFO_DEPTH) ? LPARA_PTR_W'(32'd1) :
                          LPARA_PTR_W'(PARA_I2S_FIFO_DEPTH - {26'd0, i_words_pf} + 32'd1);

  // Room: no frame needed, or every enabled line has room for a whole frame.
  assign o_wr_room = (i_words_pf == 6'd0) | ~(|(w_full_thr & i_line_mclk));

  // One library FIFO per data line.
  for (genvar gen_line_idx = 0; gen_line_idx < PARA_I2S_LINES; gen_line_idx++) begin : gen_line
    m_vlsit_afifo_top #(
      .PARA_AFIFO_DEPTH        (PARA_I2S_FIFO_DEPTH),
      .PARA_AFIFO_DATA_W       (LPARA_WORD_W),
      .PARA_AFIFO_CELL_TYPE    (PARA_I2S_SYNC_DEPTH),
      .PARA_AFIFO_MEM_USE_MACRO(32'd0)
    ) u_afifo (
      .i_clk_wr      (i_clk_mclk),
      .i_rst_n_wr    (i_rst_n_mclk),
      .i_wr_en       (i_wr_en[gen_line_idx]),
      .i_wr_data     (i_wr_data[gen_line_idx*LPARA_WORD_W +: LPARA_WORD_W]),
      .i_full_thr    (w_full_thr_val),
      .o_full        (o_wr_full[gen_line_idx]),
      .o_full_thr    (w_full_thr[gen_line_idx]),
      .o_overflow    (),
      .i_rst_n_sw    (reg_rst_n_sw),
      .o_sw_rst_busy (w_busy[gen_line_idx]),
      .i_clk_rd      (i_clk_apb),
      .i_rst_n_rd    (i_rst_n_apb),
      .i_rd_en       (reg_rd_en[gen_line_idx]),
      .i_empty_thr   ({LPARA_PTR_W{1'b0}}),
      .o_rd_data     (o_rd_data[gen_line_idx*LPARA_WORD_W +: LPARA_WORD_W]),
      .o_empty       (o_rd_empty[gen_line_idx]),
      .o_empty_thr   (),
      .o_underflow   ()
    );
  end

endmodule
