// MDL-07: independent model of the DMA handshake of one direction of the APB I2S IP.
// Source: spec.md REQ-FUNC-016, REQ-FUNC-028, REQ-FUNC-029, REQ-IF-012, INV-006, FSM dmahs (section 10.1),
//         figures WF-013 and WF-014, REQ-PARAM-002 and DEC-019 (absent unit or feature).
// Written from the specification only. The model reads pins and the level bounds of MDL-08.
// An acknowledge that is high in ENUM_ST_IDLE (single transfer) holds the request back until it is low (DIS-006, section 10.1).
// Convention: every input is sampled at the rising edge of clk with its value before the edge. lvl_lo, lvl_hi, wm, cap and
//   dma_en are the values that the IP uses at that same edge; req and single are flops, so their new value is seen at the
//   next edge.
// Limits: with lvl_known = 0 the conditions are not judged. The single is not judged while dma_en is 0 (U2), except that a
//   high acknowledge must hold it low. When the level bounds leave the request open, the model follows the observed pin for
//   this one decision and counts it in n_open.
`timescale 1ns/1ps
module i2s_dma_model #(
  parameter int DIR     = 0,   // 0 transmit, 1 receive
  parameter int DMA_EN  = 1,
  parameter int UNIT_EN = 1
) (
  input logic clk,
  input logic rst_n,
  input logic dma_en,
  input int   wm,
  input int   cap,
  input int   lvl_lo,
  input int   lvl_hi,
  input logic lvl_known,
  input logic req,
  input logic single,
  input logic ack
);
  localparam int NCHK = 10;
  string nm[1:NCHK];
  int n_ok[1:NCHK], n_bad[1:NCHK], n_open[1:NCHK];
  initial begin
    nm[1]  = "DM-01 request rises only when enabled, with the watermark condition and a low acknowledge [REQ-FUNC-016, REQ-FUNC-028]";
    nm[2]  = "DM-02 request rises when enabled and the watermark condition holds [REQ-FUNC-028, FSM dmahs]";
    nm[3]  = "DM-03 request holds until the acknowledge or the disable [REQ-FUNC-028, FSM dmahs]";
    nm[4]  = "DM-04 request falls in the cycle after the acknowledge or the disable [INV-006, FSM dmahs, WF-013]";
    nm[5]  = "DM-05 request stays low until one idle cycle after the acknowledge fell [FSM dmahs, WF-013]";
    nm[6]  = "DM-06 single is high while a word can be moved and the acknowledge is low [REQ-FUNC-029, WF-014]";
    nm[7]  = "DM-07 single is low when no word can be moved [REQ-FUNC-029]";
    nm[8]  = "DM-08 single is low in the cycle after a high acknowledge [REQ-FUNC-029, WF-014]";
    nm[9]  = "DM-09 outputs are low in reset and known [section 6.2, REQ-RESET-001]";
    nm[10] = "DM-10 outputs of an absent unit or feature are low [REQ-PARAM-002, DEC-019]";
    foreach (n_ok[i]) begin n_ok[i] = 0; n_bad[i] = 0; n_open[i] = 0; end
  end
  function automatic int total_bad();
    int s; s = 0;
    foreach (n_bad[i]) s += n_bad[i];
    return s;
  endfunction

  typedef enum int {S_IDLE, S_REQ, S_WAIT} st_t;
  st_t st;          // state that the flops of the IP hold before the current edge
  int  why;         // reason for a low request expected now: 4 or 5; for a high one: 2 or 3
  bit  op;          // the request seen at this edge was left open by the level bounds
  bit  s_lo, s_hi, s_vld;
  int  s_chk;
  int  rel;         // clock edges since the reset pin was released (2 = internal reset released)
  bit  present;
  function automatic void bad(int i);
    n_bad[i]++;
    if (n_bad[i] <= 5)
      $display("MODEL FAIL @%0t: %s dir=%0d req=%b single=%b ack=%b en=%b level=[%0d,%0d] wm=%0d cap=%0d state=%s single expected=[%b,%b]",
               $time, nm[i], DIR, req, single, ack, dma_en, lvl_lo, lvl_hi, wm, cap, st.name(), s_lo, s_hi);
  endfunction
  assign present = (DMA_EN != 0) && (UNIT_EN != 0);

  always @(negedge rst_n) begin
    st = S_IDLE; op = 0; s_vld = 0; rel = 0; why = 1;
  end

  always @(posedge clk) begin
    bit c_must, c_may, m_must, m_may;
    if (!present) begin
      begin if (req === 1'b0 && single === 1'b0) n_ok[10]++; else bad(10); end
    end else if (rst_n !== 1'b1 || rel < 2) begin
      begin if (req === 1'b0 && single === 1'b0) n_ok[9]++; else bad(9); end
      if (rst_n === 1'b1) rel++;
      else rel = 0;
      st = S_IDLE; op = 0; s_vld = 0; why = 1;
    end else begin
      begin if (!$isunknown({req, single})) n_ok[9]++; else bad(9); end
      // request at this edge against the state reached at the previous edge
      if (op) begin
        n_open[1]++; n_open[2]++;
        st = (req === 1'b1) ? S_REQ : S_IDLE;
        op = 0;
      end else if (st == S_REQ) begin
        begin if (req === 1'b1) n_ok[why == 2 ? 2 : 3]++; else bad(why == 2 ? 2 : 3); end
        if (req !== 1'b1) st = S_IDLE;     // resynchronise
      end else begin
        begin if (req === 1'b0) n_ok[why == 4 ? 4 : why == 5 ? 5 : 1]++; else bad(why == 4 ? 4 : why == 5 ? 5 : 1); end
        if (req === 1'b1 && st == S_IDLE) st = S_REQ;
      end
      // single at this edge
      if (s_vld) begin
        if (s_lo == s_hi) begin if (single === s_hi) n_ok[s_chk]++; else bad(s_chk); end
        else n_open[s_hi ? 6 : 7]++;
      end
      // next state from the inputs of this edge
      if (DIR == 0) begin
        c_must = lvl_hi <= wm; c_may = lvl_lo <= wm;
        m_must = lvl_hi < cap; m_may = lvl_lo < cap;
      end else begin
        c_must = lvl_lo >= wm; c_may = lvl_hi >= wm;
        m_must = lvl_lo > 0;   m_may = lvl_hi > 0;
      end
      if (!lvl_known) begin c_must = 0; c_may = 1; m_must = 0; m_may = 1; end
      case (st)
        S_IDLE: begin
          if (dma_en !== 1'b1 || !c_may || ack === 1'b1) why = 1;   // an acknowledge of a single is still high
          else if (c_must) begin st = S_REQ; why = 2; end
          else op = 1;
        end
        S_REQ: begin
          if (ack === 1'b1) begin st = S_WAIT; why = 4; end
          else if (dma_en !== 1'b1) begin st = S_IDLE; why = 4; end
          else why = 3;
        end
        default: begin
          why = 5;
          if (ack !== 1'b1) st = S_IDLE;
        end
      endcase
      s_vld = 1;
      if (ack === 1'b1) begin s_lo = 0; s_hi = 0; s_chk = 8; end
      else if (dma_en !== 1'b1) begin s_lo = 0; s_hi = 1; s_chk = 6; end
      else begin s_lo = m_must; s_hi = m_may; s_chk = m_must ? 6 : 7; end
    end
  end
endmodule
