// Cases of the literal part (included in the class lit_cases of qual_literal.sv): every value is taken from spec.md or worked out in the comment.
  // ---------------------------------------------------------------- MDL-07. Strings: one character for each APB clock cycle.
  task literal_dma();
    // WF-013: request, acknowledge, request low one cycle after the acknowledge rises, high again two cycles after it falls
    dt.ka("DMA WF-013 burst", 4, "0111111111111111", "0011110000011100", "0000011110000111", "0011110000111100", "2222222222222222", "2222222222222222", 4);
    // WF-014: three words, watermark 4: only the single signal, low one cycle after the acknowledge rises
    dr.ka("DMA WF-014 single", 8, r.rep("1", 24), r.rep("0", 24), "001110000000001110000000", "111000111111111000111111", "333222222222221111111111", "333222222222221111111111", 4);
    // REQ-FUNC-016: transmit condition level <= watermark; the state changes one cycle after the condition
    dt.ka("DMA transmit level = watermark", 2, "0011111", "0001111", "0000000", "0001111", "4444444", "4444444", 4);
    dt.ka("DMA transmit level = watermark + 1", 1, "0011111", "0000000", "0000000", "0001111", "5555555", "5555555", 4);
    // receive condition level >= watermark
    dr.ka("DMA receive level = watermark", 2, "0011111", "0001111", "0000000", "0001111", "4444444", "4444444", 4);
    dr.ka("DMA receive level = watermark - 1", 1, "0011111", "0000000", "0000000", "0001111", "3333333", "3333333", 4);
    // FSM dmahs REQ: the disable ends the request in the next cycle
    dt.ka("DMA disable in REQ", 4, "0011110000", "0001111000", "0000000000", "0001111000", "4444444444", "4444444444", 4);
    // FSM dmahs REQ: the level is not looked at again before the acknowledge
    dt.ka("DMA request holds when the level rises", 3, "00111111", "00011111", "00000000", "00011111", "44449999", "44449999", 4);
    // REQ-FUNC-029: single of the transmitter needs a free place: 15 of 15 no, 14 of 15 yes
    dt.ka("DMA single, transmit FIFO full", 7, "0011111", "0000000", "0000000", "0000000", "fffffff", "fffffff", 4);
    dt.ka("DMA single, one free place", 6, "0011111", "0000000", "0000000", "0001111", "eeeeeee", "eeeeeee", 4);
    // receive FIFO empty with watermark 0: 0 >= 0 requests, but there is no word for a single
    dr.ka("DMA receive empty, watermark 0", 7, "0011111", "0001111", "0000000", "0000000", "0000000", "0000000", 0);
    dt.ka("DMA not enabled", 1, "0000000", "0000000", "0000000", "0000000", "0000000", "0000000", 4);
    // FSM dmahs WAIT: no request while the acknowledge stays high; IDLE one cycle after it fell, REQ one cycle later
    dt.ka("DMA long acknowledge", 5, "0011111111111", "0001100000011", "0000111110000", "0001100000111", "1111111111111", "1111111111111", 4);
    dt.ka("DMA reset", 9, "1111", "0000", "0000", "0000", "0000", "0000", 4, 15, 1);
    da.ka("DMA feature absent", 10, "1111", "0000", "0000", "0000", "0000", "0000", 4);
    // both ends of the level bounds: with 4 or 5 words and watermark 4 the request may rise or not
    dt.ka("DMA open level, request", 7 - 1, "00111", "00011", "00000", "00011", "44444", "55555", 4);
    dt.ka("DMA open level, no request", 6, "00111", "00000", "00000", "00011", "44444", "55555", 4);
    // section 10.1, ENUM_ST_IDLE: an acknowledge of a single that is still high holds the request back; REQ one cycle after its fall
    dt.ka("DMA acknowledge of a single holds the request back", 2, "0011111111", "0000000111", "0111110000", "0000000111", "4444444444", "4444444444", 4);
    // wrong streams
    dt.bad("DM-01 request under a high acknowledge", 1, 0, "0011111111", "0001000011", "0111110000", "0000000111", "4444444444", "4444444444", 4);
    dt.bad("DM-01 request without the condition", 1, 0, "0011111", "0001111", "0000000", "0001111", "5555555", "5555555", 4);
    dt.bad("DM-01 request one cycle early", 1, 0, "0011111", "0011111", "0000000", "0001111", "4444444", "4444444", 4);
    dt.bad("DM-02 request one cycle late", 2, 0, "0011111", "0000111", "0000000", "0001111", "4444444", "4444444", 4);
    dt.bad("DM-03 request falls before the acknowledge", 3, 0, "0011111", "0001011", "0000000", "0001111", "4444444", "4444444", 4);
    dt.bad("DM-04 request one cycle too long", 4, 0, "0011111111", "0001111000", "0000011111", "0001110000", "1111111111", "1111111111", 4);
    dt.bad("DM-05 request in the cycle after the acknowledge fell", 5, 0, "00111111111", "00011000011", "00001111000", "00011000011", "11111111111", "11111111111", 4);
    dt.bad("DM-06 single missing", 6, 0, "0011111", "0000000", "0000000", "0001101", "eeeeeee", "eeeeeee", 4);
    dt.bad("DM-07 single with a full FIFO", 7, 0, "0011111", "0000000", "0000000", "0000100", "fffffff", "fffffff", 4);
    dt.bad("DM-08 single one cycle too long", 8, 0, "0011111111", "0001110000", "0000011111", "0001111000", "1111111111", "1111111111", 4);
    dt.bad("DM-09 request in reset", 9, 0, "1111", "0010", "0000", "0000", "0000", "0000", 4, 15, 1);
    da.bad("DM-10 single of an absent feature", 10, 0, "1111", "0000", "0000", "0010", "0000", "0000", 4);
  endtask

  // ---------------------------------------------------------------- MDL-08
  task literal_reg();
    logic [31:0] cw[];
    string p6w, p6d, p6o, s, t, sh, dt; int k;
    // register table of section 11.2: constants and reset values
    r.clr(); r.rd(16'h0, 32'h0001_0001); r.step(); r.ka("version 1.1", 3);
    // capability: both units, 1 line each, depth 2^4, 32 slots, all features: bits 30..24, 21, 14, 8, 4, 1, 0
    r.clr(); r.rd(16'h4, 32'h7F20_4113); r.step(); r.ka("capability, one line", 3);
    r4.clr(); r4.rd(16'h4, 32'h7F20_4443); r4.step(); r4.ka("capability, four lines (bits 6..4 and 10..8 = 4)", 3);
    r.clr(); r.rd(16'h20, 32'h7); r.rd(16'h104, 32'h2020_0201); r.rd(16'h108, 32'h201); r.rd(16'h10C, 32'h2); r.rd(16'h110, '1); r.rd(16'h114, 32'h4); r.rd(16'h118, 32'h2); r.step(); r.ka("reset values", 3);
    r.clr(); r.rd(16'h30, 0); r.rd(16'h11C, 0); r.rd(16'h11C, 0); r.step(); r.ka("unmapped and write-only read 0", 3);
    // WF-001: write of 5 to 0x114, then a read of 0x1C back to back
    r.clr(); r.wr(16'h114, 5); r.rd(16'h1C, 0); r.step(); r.ka("WF-001 one wait state", 1);
    r.clr(); r.wr(16'h114, 5); r.rd(16'h114, 5); r.step(); r.ka("register write and read back", 3);
    // WF-002: partial strobe and misaligned address are rejected in the first access cycle, no register change
    r.clr(); r.acc(1, 16'h110, 32'h1234, 0, 4'h3, 0, 1); r.acc(0, 16'h3, 0, 0, 0, 0, 1); r.rd(16'h110, '1); r.step(); r.ka("WF-002 rejected transfers", 2);
    r.clr(); r.acc(1, 16'h110, 32'h1234, 0, 4'hF, 3'b010, 1); r.rd(16'h110, '1); r.step(); r.ka("non-secure write is rejected", 2);
    // i_slverr_en = 0: byte lanes 0 and 1 of the reset value FFFFFFFF are replaced
    r.clr(); r.v.i_slverr_en = 0; r.v.i_protect_en = 0; r.acc(1, 16'h110, 32'hABCD_1234, 0, 4'h3); r.rd(16'h110, 32'hFFFF_1234); r.step(); r.ka("byte lanes", 3);
    r.clr(); repeat (3) r.wr(16'h11C, 7); r.rd(16'h118, 32'h0003_0000); r.step(); r.ka("three words: level 3, not empty, not full", 7);
    // 17 writes into 16 places: level 16, full (bit 2); raw: tx_ovr (bit 2); tx_wm (bit 0) was set at level 0
    r.clr(); repeat (17) r.wr(16'h11C, 7); r.rd(16'h118, 32'h0010_0004); r.steps(4); r.rd(16'h10, 32'h5); r.step(); r.ka("write into a full FIFO", 5);
    // WF-015: enabled cause, injection, clear while the injection bit is still high
    r.irq15(0); r.ka("WF-015 interrupt sequence", 10);
    // WF-021: line register written with three words in the FIFO: level 0, busy until the flush is done (15 cycles)
    r4.clr(); repeat (3) r4.wr(16'h11C, 7); r4.wr(16'h124, 1); r4.steps(40); r4.rd(16'h118, 32'h2); r4.step(); r4.ka("WF-021 line write flushes", 7);
    // WF-003: words C3 and 5A, frame sync low one bit before the first bit, third word C3 begins at cell 18
    cw = '{32'hC3, 32'h5A, 32'hC3, 32'h5A}; s = "100000000111111110000"; t = "001100001101011010110";
    r.tx(32'h10, FR, cw, s, t, r.rep("1", 21)); r.rd(16'h118, 32'h0001_0001); r.step(); r.ka("WF-003 words C3 and 5A", 9); r.ka("WF-003 half period 2", 15); r.ka("WF-003 frame sync", 16);
    r.tx(32'h10, FR, cw, s, t, r.rep("1", 21), 5, 5); r.ka("divider 5: half period of 5 cycles", 15);
    // left aligned: the first bit is bit 31; packed: lower half first (REQ-FUNC-010, 011)
    r.tx(32'h10, FR | 8, '{32'hC300_0000, 32'h5A00_0000, 32'hC300_0000}, s, t, r.rep("1", 21)); r.ka("left aligned words", 9);
    r.tx(32'h10, FR | 16, '{32'h005A_00C3, 32'h005A_00C3}, s, t, r.rep("1", 21)); r.ka("packed word 005A00C3", 9);
    // mono: one word in both slots (REQ-FUNC-035): C3, C3
    r.tx(32'h410, FR, '{32'hC3, 32'hC3}, s, {"00", "11000011", "11000011", "110"}, r.rep("1", 21)); r.ka("mono word in both slots", 9);
    // mute: zeros, words are still taken: 4 - 3 = 1 left (WF-018)
    r.tx(32'h810, FR, cw, s, r.rep("0", 21), r.rep("1", 21)); r.rd(16'h118, 32'h0001_0001); r.step(); r.ka("mute sends zeros and takes the words", 7);
    // preset 2, left-justified: frame sync low together with slot 0
    r.tx(32'h10, 32'h0808_0202, cw, {"11", z8, o8, "0"}, {"00", "11000011", "01011010", "1"}, r.rep("1", 19)); r.ka("left-justified", 9);
    // preset 4, PCM long: frame sync high for one slot
    r.tx(32'h10, 32'h0808_0204, cw, {"00", o8, z8, "1"}, {"00", "11000011", "01011010", "1"}, r.rep("1", 19)); r.ka("PCM long", 16);
    // WF-006: preset 3, four slots, mask D, tri-state bit, words C3, 5A, 96
    p6w = "00100000000000000000000000000000001000"; p6d = "00011000011000000000101101010010110110"; p6o = "00011111111000000001111111111111111111";
    r.tx(32'h110, 32'h0808_0403, '{32'hC3, 32'h5A, 32'h96, 32'hC3}, p6w, p6d, p6o, 2, 2, 32'hD); r.ka("WF-006 masked slot, line released", 13); r.ka("WF-006 words C3, 5A, 96", 9);
    // four lines: the words of slot 0 for lines 0 to 3 come first (REQ-FUNC-039): 80 on line 0 and line 3, 01 on line 1 in slot 0
    r4.tx(32'h10, FR, '{32'h80, 32'h01, 32'h00, 32'h80, 32'hFF, 32'h00, 32'h00, 32'h00}, {"1", z8, o8}, {"00", "90000002", "1111111"}, r.rep("1", 17)); r4.ka("four lines: words of a slot in line order", 9);
    // underrun: one frame of words, then zeros. Master without auto restart: frame 2 is completed, no frame 3 (REQ-FUNC-014, 027)
    r.tx(32'h10, FR, '{32'hC3, 32'h5A}, {"1", z8, o8, z8, o8, "111111"}, {"00", "11000011", "01011010", z8, z8, "00000"}, r.rep("1", 39)); r.steps(30); r.rd(16'h10, 32'h83); r.step(); r.ka("underrun ends in the error state", 5);
    // WF-009: auto restart: the frame sync goes on, whole frames of zeros, tx_und (bit 1) set, frames are counted (bit 7)
    r.tx(32'h90, FR, '{32'hC3, 32'h5A}, {"1", z8, o8, z8, o8, z8, o8, "0"}, {"00", "11000011", "01011010", z8, z8, z8, z8}, r.rep("1", 50)); r.steps(30); r.rd(16'h10, 32'h83); r.step(); r.ka("WF-009 underrun with auto restart", 9);
    // WF-004: words C3 and 5A; the frame sync that is low at the start is no edge
    s = "01000000001111111100000000"; t = "00011000011010110101100001";
    r.rx(0, FR, s, t); r.rd(16'h218, 32'h0002_0001); r.rd(16'h21C, 32'hC3); r.rd(16'h21C, 32'h5A); r.rd(16'h21C, 0); r.rd(16'h218, 32'h3); r.step(); r.ka("WF-004 words C3 and 5A", 8);
    r.rx(32'h800, FR, s, t); r.rd(16'h21C, 32'hFFFF_FFC3); r.rd(16'h21C, 32'h5A); r.step(); r.ka("sign extension", 8);
    r.rx(0, FR | 8, s, t); r.rd(16'h21C, 32'hC300_0000); r.rd(16'h21C, 32'h5A00_0000); r.step(); r.ka("left aligned receive words", 8);
    r.rx(0, FR | 16, s, t); r.rd(16'h218, 32'h0001_0001); r.rd(16'h21C, 32'h005A_00C3); r.step(); r.ka("packed receive word", 8);
    r.rx(0, FR, s, t, 32'h2); r.rd(16'h21C, 32'h5A); r.rd(16'h21C, 0); r.step(); r.ka("slot 0 masked", 8);
    // nine frames of two words: the 17th word finds 16 words: level 16, full, rx_ovr (bit 4), rx_wm (bit 3), tx_wm (bit 0)
    s = "1"; repeat (9) s = {s, z8, o8}; r.rx(0, FR, s, r.rep("1", 145)); r.rd(16'h218, 32'h0010_0005); r.rd(16'h10, 32'h19); r.step(); r.ka("receive overrun", 5);
    // silence for one frame (nfrm = 1) of zeros: rx_sil (bit 8); two words are below the watermark 4
    r.rx(0, FR, {"1", z8, o8, "00"}, r.rep("0", 19), '1, 1); r.rd(16'h10, 32'h101); r.step(); r.ka("silence", 5);
    // WF-012: frame sync pulse inside a frame: sync (bit 5) and the flag of the unit (bit 4 of the status), words unchanged
    r.rx(0, FR, "11000000001101111100", "00011000011010110100", '1); r.rd(16'h10, 32'h21); r.rd(16'h218, 32'h0002_0011); r.rd(16'h21C, 32'hC3); r.rd(16'h21C, 32'h5A); r.step(); r.ka("WF-012 frame sync error", 5);
    // hung: 1 * 256 master clock cycles without an edge (REQ-FUNC-023): bit 6 and the flag of the unit (bit 5 of the status)
    r.act(10, 300, 1); r.rd(16'h218, 32'h23); r.step(); r.ka("hung after 256 cycles", 5);
    // first frame sync edge of a slave without a bit clock edge in the inactive phase (10.1, ENUM_ST_ARM), and no edge at all.
    // Receiver: 67 cells hold the two words of the first frame; 131 cells hold the words 3 and 4 when the first frame is not taken.
    r.slave1(1, 1, 67); r.rd(16'h218, 32'h0002_0001); r.rd(16'h21C, 32'hC3A5_0F81); r.rd(16'h21C, 32'h5A3C_7EE7); r.step(); r.ka("slave receiver: edge while the bit clock stands still", 8);
    r.slave1(1, 0, 67); r.rd(16'h218, 32'h3); r.step(); r.ka("slave receiver: frame sync active from the load on is no edge", 7);
    r.slave1(1, 0, 131); r.rd(16'h218, 32'h0002_0001); r.rd(16'h21C, 32'h8001_F00D); r.rd(16'h21C, 32'h1234_5679); r.step(); r.ka("slave receiver: starts with the next edge", 8);
    // transmitter with 4 words: at cell 65 the third word is taken (level 1). Without the first frame, slot 1 of the second frame
    // begins at cell 97 and takes the second word (level 2), slot 0 has sent the first word
    r.slave1(0, 1, 67); r.rd(16'h118, 32'h0001_0001); r.step(); r.ka("slave transmitter: edge while the bit clock stands still", 9);
    r.slave1(0, 0, 100); r.rd(16'h118, 32'h0002_0001); r.step(); r.ka("slave transmitter: frame sync active from the load on is no edge", 9);
    // the error of an underrun during a pending flush is cancelled by it or not: one more frame, or none
    r.flush_und(2); r.ka("underrun during a pending flush, error cancelled", 17);
    r.flush_und(1); r.ka("underrun during a pending flush, error kept", 17);
    // 8 data bits in slots of 32 bits: the ones after the data width are ignored (REQ-FUNC-009); the words are there after the slots
    sh = {"01", r.rep("0", 32), r.rep("1", 32), "00"}; dt = {"000", "11000011", r.rep("1", 24), "01011010", r.rep("1", 24), "1"};
    r.rx(0, 32'h0820_0201, sh, dt); r.rd(16'h218, 32'h0002_0001); r.rd(16'h21C, 32'hC3); r.rd(16'h21C, 32'h5A); r.step(); r.ka("short words in long slots", 8);
    // The word of 8 bits is pushed after its last data bit (cell 10), 23 bit clocks before the slot ends (ASM-029): level 1, 19 cycles
    // after this edge. With packing after the last data bit of the second sample (cell 42).
    r.clr(); r.wr(16'h204, 32'h0820_0201); r.wr(16'h200, 1); r.steps(40); k = r.t + 10 * 8 + 4; r.rxc(sh, dt); r.until_t(k + 18); r.rd(16'h218, 32'h0001_0001); r.rd(16'h21C, 32'hC3); r.step(); r.ka("ASM-029 short word pushed before the slot ends", 8);
    r.clr(); r.wr(16'h204, 32'h0820_0211); r.wr(16'h200, 1); r.steps(40); k = r.t + 42 * 8 + 4; r.rxc(sh, dt); r.until_t(k - 40); r.rd(16'h218, 32'h3); r.until_t(k + 18); r.rd(16'h218, 32'h0001_0001); r.rd(16'h21C, 32'h005A_00C3); r.step(); r.ka("ASM-029 packed word after the second sample", 8);
    // ASM-030: a stopped master with bpol = 1 keeps its bit clock output high, output enable low
    r.stop1(1); r.ka("ASM-030 stopped master with inverted bit clock", 14);
    // REQ-FUNC-032: room is decided at the first sample edge. Words read before it: the frame is stored; after it: dropped, rx_ovr
    r.room9(2, 32'h9, 32'h0010_0005); r.ka("auto restart: words read before the first sample edge", 5);
    r.room9(48, 32'h19, 32'h000E_0001); r.ka("auto restart: words read after the first sample edge", 5);
    // overrun between the last sample edge of the word and the next launch edge: tx_wm, rx_wm, rx_ovr; cleared there, not set again
    r.ovr17(8, 32'h19, 1); r.drain(); r.steps(60); r.rd(16'h10, 32'h9); r.step(); r.ka("overrun seen and cleared between sample and launch edge", 5);
    // global soft reset with a shared clock
    r.gsr(0, 40); r.until_t(r.xs + 85); r.rd(16'h218, 32'h0001_0001); r.rd(16'h21C, 32'hC3A5_0F81); r.step(); r.ka("first frame after a global soft reset, receiver on the clock of the transmitter", 8);
    r.gsr(1, 40); r.until_t(r.xs + 85); r.rd(16'h218, 32'h0001_0001); r.rd(16'h21C, 32'hC3A5_0F81); r.step(); r.ka("first frame after a global soft reset, loopback", 8);
    r.gsr(4, 40); r.until_t(r.xs + 85); r.rd(16'h218, 32'h0001_0001); r.rd(16'h21C, 32'hC3A5_0F81); r.step(); r.ka("first frame after a global soft reset, loopback with idle level", 8);
    r.gsr(2, 70); r.drain(); r.ka("first frame after a global soft reset, transmitter on the clock of the receiver", 9);
    r.first1(); r.until_t(r.xs + 85); r.rd(16'h218, 32'h0001_0001); r.rd(16'h21C, 32'hC3A5_0F81); r.step(); r.ka("first frame of the first start on the clock of the other unit without an inactive level", 8);
    r.gsr(3, 40); r.until_t(r.xs + 85); r.rd(16'h218, 32'h13); r.step(); r.ka("ASM-028 cut frame after a global soft reset", 3);
    // WF-020: group start: both clocks and frame syncs in the same cycle, 8 cycles after the second enable
    r.group(0); r.ka("WF-020 group start", 18);

    // DEC-007: after a reset of one clock domain the global soft reset makes the FIFO usable again
    r.clr(); repeat (3) r.wr(16'h11C, 7); r.v.i_rst_n_mclk = 0; r.steps(3); r.v.i_rst_n_mclk = 1; r.steps(8); r.wr(16'h8, 1); r.steps(60); repeat (2) r.wr(16'h11C, 7); r.rd(16'h118, 32'h0002_0000); r.step(); r.ka("reset of the master clock domain alone, then global soft reset", 7);
    // hardware reset in the middle of a frame: every output low, registers at their reset values
    r.tx(32'h10, FR, cw, "1000", "0011", "1111"); r.v.i_rst_n_apb = 0; r.v.i_rst_n_mclk = 0; r.ov = 0; r.steps(3); r.v.i_rst_n_apb = 1; r.v.i_rst_n_mclk = 1; r.steps(4); r.rd(16'h104, 32'h2020_0201); r.rd(16'h118, 32'h2); r.step(); r.ka("hardware reset in a frame", 14);
    // wrong streams: one fault for each check
    r.clr(); r.acc(1, 16'h114, 5, 0, 15, 0, 0, 0, 1); r.steps(2); r.bad("RM-01 one wait state too many", 1);
    r.clr(); r.acc(0, 16'h114, 0, 4, 0, 0, 0, 1); r.steps(2); r.bad("RM-01 no wait state", 1);
    r.clr(); r.acc(0, 16'h114, 0, 4, 0, 0, 0, 0, 0, 1); r.steps(2); r.bad("RM-02 error on a good transfer", 2);
    r.clr(); r.acc(1, 16'h110, 0, 0, 3, 0, 1, 0, 0, 1); r.steps(2); r.bad("RM-02 no error on a partial strobe", 2);
    r.clr(); r.rd(16'h0, 32'h0001_0000); r.step(); r.bad("RM-03 wrong version", 3);
    r.clr(); r.wr(16'h114, 5); r.rd(16'h114, 4); r.step(); r.bad("RM-03 write not taken", 3);
    r.clr(); r.rd(16'h10, 32'h3); r.step(); r.bad("RM-04 cause tx_und without an event", 4);
    r.clr(); r.wr(16'h18, 2); r.steps(3); r.rd(16'h10, 32'h1); r.step(); r.bad("RM-05 injected cause missing", 5);
    r.clr(); r.wr(16'h200, 1); r.rd(16'hC, 0); r.step(); r.bad("RM-06 busy low in an enabled unit", 6);
    r.clr(); repeat (3) r.wr(16'h11C, 7); r.rd(16'h118, 32'h0002_0000); r.step(); r.bad("RM-07 level 2 instead of 3", 7);
    r.clr(); r.rd(16'h118, 32'h0); r.step(); r.bad("RM-07 empty flag missing", 7);
    s = "01000000001111111100000000"; t = "00011000011010110101100001";
    r.rx(0, FR, s, t); r.rd(16'h21C, 32'hC2); r.step(); r.bad("RM-08 last bit of a received word", 8);
    r.rx(0, FR, s, t); r.rd(16'h21C, 32'h5A); r.step(); r.bad("RM-08 words exchanged", 8);
    s = "100000000111111110000";
    r.tx(32'h10, FR, cw, s, "001100001001011010110", r.rep("1", 21)); r.bad("RM-09 last bit of a sent word", 9);
    r.tx(32'h10, FR, cw, s, "000110000110101101011", r.rep("1", 21)); r.bad("RM-09 data one bit late", 9);
    // frame 3 underruns after the flush is done, so a frame 4 is not allowed
    r.flush_und(3); r.bad("RM-17 frame after an underrun that came after the flush", 17);
    // the same stream: the level shows a word 4 cycles before the last data bit (cell 10) is sampled
    sh = {"01", r.rep("0", 32), r.rep("1", 32), "00"}; dt = {"000", "11000011", r.rep("1", 24), "01011010", r.rep("1", 24), "1"};
    r.clr(); r.wr(16'h204, 32'h0820_0201); r.wr(16'h200, 1); r.steps(40); k = r.t + 10 * 8 + 4; r.rxc(sh, dt); r.until_t(k - 5); r.rd(16'h218, 32'h0001_0001); r.step(); r.bad("RM-07 word visible before its last data bit", 7);
    // the word is not in the FIFO 19 cycles after its last data bit, the slot goes on for 23 bit clocks
    r.clr(); r.wr(16'h204, 32'h0820_0201); r.wr(16'h200, 1); r.steps(40); k = r.t + 10 * 8 + 4; r.rxc(sh, dt); r.until_t(k + 18); r.rd(16'h218, 32'h3); r.step(); r.bad("RM-07 short word only at the end of the slot", 7);
    r.stop1(0); r.bad("RM-14 bit clock low in a stopped master with inverted polarity", 14);
    r.ovr17(-1, 32'h19, 0); r.step(); r.bad("RM-04 overrun before the last sample edge", 4);
    r.room9(2, 32'h19, 32'h0010_0005); r.bad("RM-04 overrun although the frame fits at the first sample edge", 4);
    r.room9(48, 32'h9, 32'h000E_0001); r.bad("RM-05 overrun of a dropped frame missing", 5);
    r.ovr17(300, 32'h9, 0); r.step(); r.bad("RM-05 overrun missing", 5);
    r.gsr(0, 40); r.until_t(r.xs + 85); r.rd(16'h218, 32'h3); r.step(); r.bad("RM-07 first frame after a global soft reset missed", 7);
    r.first1(); r.until_t(r.xs + 85); r.rd(16'h218, 32'h3); r.step(); r.bad("RM-07 first frame of the first start on the clock of the other unit missed", 7);
    r.gsr(1, 40); r.until_t(r.xs + 85); r.rd(16'h218, 32'h3); r.step(); r.bad("RM-07 first loopback frame after a global soft reset missed", 7);
    r.gsr(2, 70, 1); r.drain(); r.bad("RM-09 first frame after a global soft reset missed by the transmitter", 9);
    // slave receiver with inverted bit clock, stopped again: its bit clock output is high
    r.clr(); r.wr(16'h208, 32'h1201); r.wr(16'h200, 1); r.steps(60); r.wr(16'h200, 0); r.steps(60); r.ov.br = 1; r.steps(2); r.bad("RM-14 bit clock high in a stopped slave with inverted polarity", 14);
    r.slave1(1, 1, 67); r.rd(16'h218, 32'h3); r.step(); r.bad("RM-07 first frame of a slave receiver missed", 7);
    r.slave1(1, 0, 67); r.rd(16'h218, 32'h0002_0001); r.step(); r.bad("RM-07 frame taken without a frame sync edge", 7);
    r.slave1(0, 1, 40, 1); r.bad("RM-09 first frame of a slave transmitter missed", 9);
    r.irq15(1); r.bad("RM-10 combined interrupt one cycle late", 10);
    r.irq15(2); r.bad("RM-11 transmit interrupt missing", 11);
    r.irq15(3); r.bad("RM-12 receive interrupt for a transmit cause", 12);
    t = p6o; t.putc(20, "0");
    r.tx(32'h110, 32'h0808_0403, '{32'hC3, 32'h5A, 32'h96, 32'hC3}, p6w, p6d, t, 2, 2, 32'hD); r.bad("RM-13 output enable low in a slot", 13);
    t = p6o; t.putc(14, "1");
    r.tx(32'h110, 32'h0808_0403, '{32'hC3, 32'h5A, 32'h96, 32'hC3}, p6w, p6d, t, 2, 2, 32'hD); r.bad("RM-13 output enable high in a masked slot", 13);
    r.clr(); r.steps(20); r.ov.br = 1; r.steps(2); r.bad("RM-14 bit clock of a stopped unit", 14);
    t = "001100001101011010110";
    r.tx(32'h10, FR, cw, s, t, r.rep("1", 21), 2, 3); r.bad("RM-15 half period 3 with divider 2", 15);
    r.tx(32'h10, FR, cw, "100000000011111110000", t, r.rep("1", 21)); r.bad("RM-16 frame sync one bit too long", 16);
    r.tx(32'h10, FR, cw, {"1", z8, o8, "1111"}, {"00", "11000011", "01011010", "000"}, r.rep("1", 21)); r.bad("RM-17 no second frame", 17);
    r.act(4, 60, 0); r.bad("RM-17 frame after the disable", 17);
    r.group(1); r.bad("RM-18 receiver one cycle later", 18);
    r.group(-1); r.bad("RM-18 transmitter one cycle later", 18);
  endtask

  // ---------------------------------------------------------------- windows: distances with both clocks at the same period (derivation in NOTES.md)
  task windows();
    r.win("received word to the level", 0, 4, 18);
    r.win("sent word to the level", 1, 0, 10);
    r.win("underrun to the raw cause", 2, 1, 11);
    r.win1("enable to the master start, lower end", 3, 1, 1, 2); r.win1("enable to the master start, upper end", 3, 1, 34, 33);
    r.win("disable to the next frame", 4, -3, 14);
    r.win("mask to the frame", 5, 1, 33);
    r.win("mute to the frame", 6, 1, 16);
    r.win("word to its slot", 7, 2, 17);
    r.win("last frame to busy low", 8, 1, 9);
    r.win1("flush to busy low, upper end", 9, 0, 37, 36);
    r.win("hung", 10, 257, 270);
    r.win("free place to the received word", 11, -5, 21);
    r.win("slave enable to the frame sync", 12, 0, 25);
    r.win1("half period, lower end", 13, 1, 1, 2); r.win1("half period, upper end", 13, 1, 3, 2);
    r.win1("injection to the pin, lower end", 14, 1, 2, 3); r.win1("injection to the pin, upper end", 14, 1, 4, 3);
    r.win1("write into a full FIFO to the pin, lower end", 15, 1, 2, 3); r.win1("write into a full FIFO to the pin, upper end", 15, 1, 5, 4);
    r.win1("flush to busy low, lower end", 16, 1, 15, 16);
  endtask
  task sweeps();
    r.sweep(4, -12, 20); r.sweep(12, -16, 36); r.sweep(15, 0, 9); r.sweep(16, 3, 30);
  endtask
