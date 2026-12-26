// Loopback predictor (verification model MDL-02). Written from the specification: REQ-FUNC-003 (most significant bit
// first), REQ-FUNC-009 (bits after the data width are zero), REQ-FUNC-011 (a masked slot sends zeros and takes no word;
// a masked receive slot gives no word), REQ-FUNC-012 (order of slots and lines) and REQ-FUNC-039 (loopback). It builds the
// bits of every slot and reads them back; it uses no signal, constant or function of the design.
//   txw    transmit words in the order of the writes      tx_dw, rx_dw  data widths      slot_w  slot width
//   result the words that the receive FIFO must give, in the order of the reads
function automatic void lpbk_predict(ref logic [31:0] txw [$], ref logic [31:0] rxw [$], input int nslot, input int slot_w,
                                     input int tx_dw, input int rx_dw, input logic [31:0] tx_mask, input logic [31:0] rx_mask, input int lines);
  int k, per; bit serial [0:31]; logic [31:0] w, r;
  rxw.delete(); k = 0; per = 0;
  for (int s = 0; s < nslot; s++) if (tx_mask[s]) per += lines;
  while (per > 0 && k + per <= txw.size())
    for (int s = 0; s < nslot; s++) for (int l = 0; l < lines; l++) begin
      w = 32'h0; if (tx_mask[s]) begin w = txw[k]; k++; end
      for (int b = 0; b < 32; b++) serial[b] = (b < tx_dw && b < slot_w) ? w[tx_dw - 1 - b] : 1'b0;
      r = 32'h0; for (int b = 0; b < rx_dw; b++) r = {r[30:0], serial[b]};
      if (rx_mask[s]) rxw.push_back(r);
    end
endfunction
