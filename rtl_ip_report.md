# RTL IP Report — VLSIT APB I2S — version 1.1 (BUG-001 to BUG-008, F-01 to F-09; BUG-010, BUG-011) — plan version 3

Status: Implemented

Plan version 1 and plan version 2 (section 8.12, the correction of BUG-010 and BUG-011) and plan version 3 (section 8.13, the correction of BUG-012) are implemented. Section 9 describes the result of all three.

Plan version 1 was approved by the user on 2026-12-23 ("APPROVE"), plan version 2 on 2026-12-24 ("APPROVE") and plan version 3 on 2026-12-25 ("APPROVE"). Sections 1 to 8 describe the plan and version 1.0 of the RTL, so their line numbers refer to version 1.0. Section 9 describes the result.

Decision page for a quick reading: sections 8.3 (strategy), 8.7 (registers), 8.9 (defects) and 8.11 (decisions).

## 1. Inputs and scope

| Item | Value |
|---|---|
| RTL directories | `rtl/`; 12 files, 12 modules (one is the generated register block) |
| Top module | `m_vlsit_apb_i2s_top` |
| Specification | `spec/VLSIT_APB_I2S_HDS.md` v0.1; register workbook `spec/I2S_CSR.xlsx` and `spec/I2S_CSR.json` |
| Requirement source | User request of 2026-12-23 ("Plan all of it") for BUG-001 to BUG-007 and features F-01 to F-09 of `review/I2S_spec_rtl_review_and_feature_gap.md`; BUG-008 was found while this plan was prepared |
| Task-start snapshot | `work/data/snapshot_v1_0` (repository commit efd0ff2) |
| Tools available | Verilator 5.054 (simulation and lint); no CDC, synthesis or timing tool was used |
| Analysis limits | Text-level scan: compiler directives and generate blocks are not elaborated. The library modules of `000_Common`, `001_AsyncGrayFIFO` and `010_Async4PhaseHandshake` were not reviewed |
| Pre-existing working-tree changes | None in `rtl/`, `spec/` and `verification/` |

Before this plan was approved, the existing testbench and a set of measurement probes were run on the unchanged RTL, as announced to the user. Results: section 8.10. No file of `rtl/`, `spec/` or `verification/` was changed.

## 2. Hierarchy (top-down)

**Hierarchy (top-down)**

| Level | Instance path | Module | Count at this level | Count basis | Source |
| --- | --- | --- | --- | --- | --- |
| 0 | m_vlsit_apb_i2s_top | m_vlsit_apb_i2s_top | 1 | top module | m_vlsit_apb_i2s_top.sv:19 |
| 1 | u_csr_i2s | m_vlsit_csr_i2s | 1 |  | m_vlsit_apb_i2s_top.sv:299 |
| 2 | u_csr_i2s.u_rd_ack_sync | m_vlsit_csr_sync | 1 | if(PARA_ASYNCHRONOUS == 32'd1) conditional | csr/m_vlsit_csr_i2s.sv:634 |
| 2 | u_csr_i2s.u_wr_ack_sync | m_vlsit_csr_sync | 1 | if(PARA_ASYNCHRONOUS == 32'd1) conditional | csr/m_vlsit_csr_i2s.sv:657 |
| 2 | u_csr_i2s.u_rd_req_sync | m_vlsit_csr_sync | 1 | if(PARA_ASYNCHRONOUS == 32'd1) conditional | csr/m_vlsit_csr_i2s.sv:678 |
| 2 | u_csr_i2s.u_wr_req_sync | m_vlsit_csr_sync | 1 | if(PARA_ASYNCHRONOUS == 32'd1) conditional | csr/m_vlsit_csr_i2s.sv:696 |
| 1 | u_regctl | m_vlsit_i2s_regctl | 1 |  | m_vlsit_apb_i2s_top.sv:467 |
| 1 | u_irq | m_vlsit_i2s_irq | 1 |  | m_vlsit_apb_i2s_top.sv:526 |
| 1 | u_cfgsync_tx | m_vlsit_i2s_cfgsync | 1 | if(PARA_I2S_TX_EN != 32'd0) conditional | m_vlsit_apb_i2s_top.sv:605 |
| 1 | u_txfifo | m_vlsit_i2s_txfifo | 1 | if(PARA_I2S_TX_EN != 32'd0) conditional | m_vlsit_apb_i2s_top.sv:670 |
| 1 | u_frame_0 | m_vlsit_i2s_frame | 1 | if(PARA_I2S_TX_EN != 32'd0) conditional | m_vlsit_apb_i2s_top.sv:695 |
| 1 | u_txser | m_vlsit_i2s_txser | 1 | if(PARA_I2S_TX_EN != 32'd0) conditional | m_vlsit_apb_i2s_top.sv:769 |
| 1 | u_cfgsync_rx | m_vlsit_i2s_cfgsync | 1 | if(PARA_I2S_RX_EN != 32'd0) conditional | m_vlsit_apb_i2s_top.sv:888 |
| 1 | u_rxfifo | m_vlsit_i2s_rxfifo | 1 | if(PARA_I2S_RX_EN != 32'd0) conditional | m_vlsit_apb_i2s_top.sv:953 |
| 1 | u_frame_1 | m_vlsit_i2s_frame | 1 | if(PARA_I2S_RX_EN != 32'd0) conditional | m_vlsit_apb_i2s_top.sv:976 |
| 1 | u_rxdes | m_vlsit_i2s_rxdes | 1 | if(PARA_I2S_RX_EN != 32'd0) conditional | m_vlsit_apb_i2s_top.sv:1050 |
| 1 | u_dmahs_tx | m_vlsit_i2s_dmahs | 1 | if((PARA_I2S_DMA_EN != 32'd0) && (PARA_I2S_TX_EN != 32'd0)) conditional | m_vlsit_apb_i2s_top.sv:1096 |
| 1 | u_dmahs_rx | m_vlsit_i2s_dmahs | 1 | if((PARA_I2S_DMA_EN != 32'd0) && (PARA_I2S_RX_EN != 32'd0)) conditional | m_vlsit_apb_i2s_top.sv:1114 |

**Instance totals under the top**

| Module | Total instances under the top | Parent modules | Source |
| --- | --- | --- | --- |
| m_vlsit_csr_i2s | 1 | m_vlsit_apb_i2s_top | csr/m_vlsit_csr_i2s.sv:15 |
| m_vlsit_csr_sync | 4 | m_vlsit_csr_i2s | csr/m_vlsit_csr_sync.sv:17 |
| m_vlsit_i2s_cfgsync | 2 | m_vlsit_apb_i2s_top | m_vlsit_i2s_cfgsync.sv:23 |
| m_vlsit_i2s_dmahs | 2 | m_vlsit_apb_i2s_top | m_vlsit_i2s_dmahs.sv:18 |
| m_vlsit_i2s_frame | 2 | m_vlsit_apb_i2s_top | m_vlsit_i2s_frame.sv:24 |
| m_vlsit_i2s_irq | 1 | m_vlsit_apb_i2s_top | m_vlsit_i2s_irq.sv:20 |
| m_vlsit_i2s_regctl | 1 | m_vlsit_apb_i2s_top | m_vlsit_i2s_regctl.sv:22 |
| m_vlsit_i2s_rxdes | 1 | m_vlsit_apb_i2s_top | m_vlsit_i2s_rxdes.sv:21 |
| m_vlsit_i2s_rxfifo | 1 | m_vlsit_apb_i2s_top | m_vlsit_i2s_rxfifo.sv:22 |
| m_vlsit_i2s_txfifo | 1 | m_vlsit_apb_i2s_top | m_vlsit_i2s_txfifo.sv:21 |
| m_vlsit_i2s_txser | 1 | m_vlsit_apb_i2s_top | m_vlsit_i2s_txser.sv:21 |

Instances of modules outside the scanned tree:

| Parent | Instance | Module | Source |
| --- | --- | --- | --- |
| m_vlsit_apb_i2s_top | u_rstsync_apb | m_vlsit_rst_sync | m_vlsit_apb_i2s_top.sv:282 |
| m_vlsit_apb_i2s_top | u_rstsync_mclk | m_vlsit_rst_sync | m_vlsit_apb_i2s_top.sv:290 |
| m_vlsit_i2s_cfgsync | u_ahs4_snap | m_vlsit_ahs4_top | m_vlsit_i2s_cfgsync.sv:181 |
| m_vlsit_i2s_cfgsync | u_ahs4_mask | m_vlsit_ahs4_top | m_vlsit_i2s_cfgsync.sv:240 |
| m_vlsit_i2s_cfgsync | u_sync_en | m_vlsit_afifo_cell_sync | m_vlsit_i2s_cfgsync.sv:276 |
| m_vlsit_i2s_cfgsync | u_sync_busy | m_vlsit_afifo_cell_sync | m_vlsit_i2s_cfgsync.sv:287 |
| m_vlsit_i2s_cfgsync | u_event_req | m_vlsit_event_sync | m_vlsit_i2s_cfgsync.sv:300 |
| m_vlsit_i2s_cfgsync | u_event_unit | m_vlsit_event_sync | m_vlsit_i2s_cfgsync.sv:317 |
| m_vlsit_i2s_frame | u_sync_bclk | m_vlsit_afifo_cell_sync | m_vlsit_i2s_frame.sv:332 |
| m_vlsit_i2s_frame | u_sync_ws | m_vlsit_afifo_cell_sync | m_vlsit_i2s_frame.sv:342 |
| m_vlsit_i2s_rxdes | u_sync_sdi | m_vlsit_afifo_cell_sync | m_vlsit_i2s_rxdes.sv:131 |
| m_vlsit_i2s_rxfifo | u_sync_pgray | m_vlsit_afifo_sync | m_vlsit_i2s_rxfifo.sv:129 |
| m_vlsit_i2s_rxfifo | u_event_done | m_vlsit_event_sync | m_vlsit_i2s_rxfifo.sv:189 |
| m_vlsit_i2s_rxfifo | u_afifo | m_vlsit_afifo_top | m_vlsit_i2s_rxfifo.sv:211 |
| m_vlsit_i2s_txfifo | u_sync_pgray | m_vlsit_afifo_sync | m_vlsit_i2s_txfifo.sv:160 |
| m_vlsit_i2s_txfifo | u_afifo | m_vlsit_afifo_top | m_vlsit_i2s_txfifo.sv:184 |
| m_vlsit_csr_sync | u_sync | m_vlsit_afifo_cell_sync | csr/m_vlsit_csr_sync.sv:33 |

Unresolved or unreachable modules: the 17 instances above belong to the shared libraries `000_Common`, `001_AsyncGrayFIFO` and `010_Async4PhaseHandshake`. All of them exist in the repository.

## 3. Block diagrams

### 3.1 TOP block diagram: `m_vlsit_apb_i2s_top`

![Block diagram of m_vlsit_apb_i2s_top](review/figures/top_m_vlsit_apb_i2s_top.svg)

Source: `review/figures/top_m_vlsit_apb_i2s_top.drawio`; content: one arrow per main data or control connection. Not drawn: pins, the event and level return paths, and the shared clock between the two frame engines; see sections 4 and 5.

### 3.2 Level 1 block diagrams

#### Level 1 block diagram: `m_vlsit_csr_i2s`

![Block diagram of m_vlsit_csr_i2s](review/figures/l1_m_vlsit_csr_i2s.svg)

Source: `review/figures/l1_m_vlsit_csr_i2s.drawio`; content: blocks only. These synchronizers exist only with `PARA_ASYNCHRONOUS` = 1; the I2S top uses 0, so the delivered design has none of them.

### 3.3 Level 2 block diagrams

None: no project module at level 2 has child instances of its own. The library cells inside the level 1 modules are listed in section 2.

### 3.4 draw.io diagram

Not produced: the diagrams above cover every module that has child instances, and the specification already holds the detailed block and FSM figures in `spec/figures`.

## 4. Functional analysis by instance

| Instance (path) | Module | Role in the IP | Receives from | Sends to | Behavior across the interface | Evidence |
|---|---|---|---|---|---|---|
| `u_csr_i2s` | `m_vlsit_csr_i2s` | Generated APB4 register block | APB pins; status of `u_regctl` and `u_irq` | Configuration to both units; register events to `u_regctl` | One wait state; all fields in the APB clock domain | `rtl/m_vlsit_apb_i2s_top.sv:299` |
| `u_regctl` | `m_vlsit_i2s_regctl` | Turns data register accesses into FIFO pushes and pops; runs flush and soft reset | Register events, levels and flush-done pulses of both FIFOs | Line write and read enables, flush requests, levels, watermark conditions | Words are served line by line in a fixed order; a request stays pending until the FIFO reports done | `rtl/m_vlsit_apb_i2s_top.sv:467` |
| `u_irq` | `m_vlsit_i2s_irq` | Eight causes, one interrupt output | Watermark conditions, overflow, unit events | Raw set strobes to the register block; `o_int_i2s` | A cause pulse sets a sticky raw bit; the output is a registered OR of the masked status | `rtl/m_vlsit_apb_i2s_top.sv:526` |
| `gen_tx.u_cfgsync_tx`, `gen_rx.u_cfgsync_rx` | `m_vlsit_i2s_cfgsync` | Moves the configuration of one unit to the master clock and its events back | Register fields, requests of `u_regctl`, events of the frame engine | Configuration snapshot, mask, enable, flush and reset events to the frame engine | Four-phase handshake for the snapshot (101 bits) and for the mask; level and event synchronizers for the rest | `rtl/m_vlsit_i2s_cfgsync.sv:181` |
| `gen_tx.u_txfifo` | `m_vlsit_i2s_txfifo` | One asynchronous FIFO per transmit line | Words from the register block, pops of `u_txser` | Head words, empty flags, whole-frame ready flag | Gray pointers inside the library FIFO; the level uses a Gray pop count | `rtl/m_vlsit_i2s_txfifo.sv:171` |
| `gen_rx.u_rxfifo` | `m_vlsit_i2s_rxfifo` | One asynchronous FIFO per receive line | Words of `u_rxdes`, pops of `u_regctl` | Head words, level, whole-frame room flag | Same scheme in the other direction | `rtl/m_vlsit_i2s_rxfifo.sv:201` |
| `gen_tx.u_frame_0`, `gen_rx.u_frame_1` | `m_vlsit_i2s_frame` | Bit clock, frame sync, slot and bit counters, error recovery of one unit | Snapshot, enable, pins, FIFO ready or room, underrun or overrun pulse | Launch description to `u_txser` or sample context to `u_rxdes`; pins; events | Single master clock domain; the bit clock is a signal and is used through edge ticks | `rtl/m_vlsit_i2s_frame.sv:460` |
| `gen_tx.u_txser` | `m_vlsit_i2s_txser` | Pops words, aligns and shifts them out | Launch description, FIFO head words | Data lines, output enable, underrun pulse | One pop per enabled slot on all lines together; an empty line stops the pop and raises the underrun | `rtl/m_vlsit_i2s_txser.sv:87` |
| `gen_rx.u_rxdes` | `m_vlsit_i2s_rxdes` | Synchronizes and assembles the received samples | Data pins, sample context | FIFO writes, overrun pulse | One push per sample or packed pair on all lines together; a full line drops the push and raises the overrun | `rtl/m_vlsit_i2s_rxdes.sv:80` |
| `gen_dma_tx.u_dmahs_tx`, `gen_dma_rx.u_dmahs_rx` | `m_vlsit_i2s_dmahs` | DMA request and acknowledge handshake | Watermark condition, full or empty flag, acknowledge pin | `o_dma_*_req`, `o_dma_*_single` | The request rises on the watermark condition and falls after the acknowledge | `rtl/m_vlsit_apb_i2s_top.sv:1096` |

## 5. Module interfaces and signals

The tables are generated from the port lists. The function is the group comment of the RTL followed by the signal name; the clock domain of the crossing modules follows the same comments.

### 5.1 `m_vlsit_apb_i2s_top`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | `1` | APB clock | clock | APB4 | Clocks and resets: clk apb | `rtl/m_vlsit_apb_i2s_top.sv:100` |
| `i_rst_n_apb` | input | `1` | asynchronous assertion | reset | APB4 | Clocks and resets: rst n apb | `rtl/m_vlsit_apb_i2s_top.sv:101` |
| `i_clk_mclk` | input | `1` | master clock | clock | custom | Clocks and resets: clk mclk | `rtl/m_vlsit_apb_i2s_top.sv:102` |
| `i_rst_n_mclk` | input | `1` | asynchronous assertion | reset | custom | Clocks and resets: rst n mclk | `rtl/m_vlsit_apb_i2s_top.sv:103` |
| `i_apb_psel` | input | `1` | APB clock | level | APB4 | APB4 completer: apb psel | `rtl/m_vlsit_apb_i2s_top.sv:106` |
| `i_apb_penable` | input | `1` | APB clock | level | APB4 | APB4 completer: apb penable | `rtl/m_vlsit_apb_i2s_top.sv:107` |
| `i_apb_pwrite` | input | `1` | APB clock | level | APB4 | APB4 completer: apb pwrite | `rtl/m_vlsit_apb_i2s_top.sv:108` |
| `i_apb_paddr` | input | `[LPARA_ADDR_W-1:0]` | APB clock | bus | APB4 | APB4 completer: apb paddr | `rtl/m_vlsit_apb_i2s_top.sv:109` |
| `i_apb_pwdata` | input | `[LPARA_DATA_W-1:0]` | APB clock | bus | APB4 | APB4 completer: apb pwdata | `rtl/m_vlsit_apb_i2s_top.sv:110` |
| `i_apb_pstrb` | input | `[3:0]` | APB clock | bus | APB4 | APB4 completer: apb pstrb | `rtl/m_vlsit_apb_i2s_top.sv:111` |
| `i_apb_pprot` | input | `[2:0]` | APB clock | bus | APB4 | APB4 completer: apb pprot | `rtl/m_vlsit_apb_i2s_top.sv:112` |
| `o_apb_pready` | output | `1` | APB clock | level | APB4 | APB4 completer: apb pready | `rtl/m_vlsit_apb_i2s_top.sv:113` |
| `o_apb_pslverr` | output | `1` | APB clock | level | APB4 | APB4 completer: apb pslverr | `rtl/m_vlsit_apb_i2s_top.sv:114` |
| `o_apb_prdata` | output | `[LPARA_DATA_W-1:0]` | APB clock | bus | APB4 | APB4 completer: apb prdata | `rtl/m_vlsit_apb_i2s_top.sv:115` |
| `i_protect_en` | input | `1` | APB clock | level | custom | Static configuration of the register block: protect en | `rtl/m_vlsit_apb_i2s_top.sv:118` |
| `i_slverr_en` | input | `1` | APB clock | level | custom | Static configuration of the register block: slverr en | `rtl/m_vlsit_apb_i2s_top.sv:119` |
| `o_bclk_tx` | output | `1` | master clock | level | I2S | Transmit serial interface: bclk tx | `rtl/m_vlsit_apb_i2s_top.sv:122` |
| `o_bclk_tx_oe` | output | `1` | master clock | level | I2S | Transmit serial interface: bclk tx oe | `rtl/m_vlsit_apb_i2s_top.sv:123` |
| `i_bclk_tx` | input | `1` | asynchronous pin | level | I2S | Transmit serial interface: bclk tx | `rtl/m_vlsit_apb_i2s_top.sv:124` |
| `o_ws_tx` | output | `1` | master clock | level | I2S | Transmit serial interface: ws tx | `rtl/m_vlsit_apb_i2s_top.sv:125` |
| `o_ws_tx_oe` | output | `1` | master clock | level | I2S | Transmit serial interface: ws tx oe | `rtl/m_vlsit_apb_i2s_top.sv:126` |
| `i_ws_tx` | input | `1` | asynchronous pin | level | I2S | Transmit serial interface: ws tx | `rtl/m_vlsit_apb_i2s_top.sv:127` |
| `o_sdo_0` | output | `1` | master clock | level | I2S | Transmit serial interface: sdo 0 | `rtl/m_vlsit_apb_i2s_top.sv:128` |
| `o_sdo_1` | output | `1` | master clock | level | I2S | Transmit serial interface: sdo 1 | `rtl/m_vlsit_apb_i2s_top.sv:129` |
| `o_sdo_2` | output | `1` | master clock | level | I2S | Transmit serial interface: sdo 2 | `rtl/m_vlsit_apb_i2s_top.sv:130` |
| `o_sdo_3` | output | `1` | master clock | level | I2S | Transmit serial interface: sdo 3 | `rtl/m_vlsit_apb_i2s_top.sv:131` |
| `o_sdo_oe` | output | `1` | master clock | level | I2S | Transmit serial interface: sdo oe | `rtl/m_vlsit_apb_i2s_top.sv:132` |
| `o_bclk_rx` | output | `1` | master clock | level | I2S | Receive serial interface: bclk rx | `rtl/m_vlsit_apb_i2s_top.sv:135` |
| `o_bclk_rx_oe` | output | `1` | master clock | level | I2S | Receive serial interface: bclk rx oe | `rtl/m_vlsit_apb_i2s_top.sv:136` |
| `i_bclk_rx` | input | `1` | asynchronous pin | level | I2S | Receive serial interface: bclk rx | `rtl/m_vlsit_apb_i2s_top.sv:137` |
| `o_ws_rx` | output | `1` | master clock | level | I2S | Receive serial interface: ws rx | `rtl/m_vlsit_apb_i2s_top.sv:138` |
| `o_ws_rx_oe` | output | `1` | master clock | level | I2S | Receive serial interface: ws rx oe | `rtl/m_vlsit_apb_i2s_top.sv:139` |
| `i_ws_rx` | input | `1` | asynchronous pin | level | I2S | Receive serial interface: ws rx | `rtl/m_vlsit_apb_i2s_top.sv:140` |
| `i_sdi_0` | input | `1` | asynchronous pin | level | I2S | Receive serial interface: sdi 0 | `rtl/m_vlsit_apb_i2s_top.sv:141` |
| `i_sdi_1` | input | `1` | asynchronous pin | level | I2S | Receive serial interface: sdi 1 | `rtl/m_vlsit_apb_i2s_top.sv:142` |
| `i_sdi_2` | input | `1` | asynchronous pin | level | I2S | Receive serial interface: sdi 2 | `rtl/m_vlsit_apb_i2s_top.sv:143` |
| `i_sdi_3` | input | `1` | asynchronous pin | level | I2S | Receive serial interface: sdi 3 | `rtl/m_vlsit_apb_i2s_top.sv:144` |
| `o_dma_tx_req` | output | `1` | APB clock | level | custom request and acknowledge | DMA handshake: dma tx req | `rtl/m_vlsit_apb_i2s_top.sv:147` |
| `i_dma_tx_ack` | input | `1` | APB clock | level | custom request and acknowledge | DMA handshake: dma tx ack | `rtl/m_vlsit_apb_i2s_top.sv:148` |
| `o_dma_tx_single` | output | `1` | APB clock | level | custom request and acknowledge | DMA handshake: dma tx single | `rtl/m_vlsit_apb_i2s_top.sv:149` |
| `o_dma_rx_req` | output | `1` | APB clock | level | custom request and acknowledge | DMA handshake: dma rx req | `rtl/m_vlsit_apb_i2s_top.sv:150` |
| `i_dma_rx_ack` | input | `1` | APB clock | level | custom request and acknowledge | DMA handshake: dma rx ack | `rtl/m_vlsit_apb_i2s_top.sv:151` |
| `o_dma_rx_single` | output | `1` | APB clock | level | custom request and acknowledge | DMA handshake: dma rx single | `rtl/m_vlsit_apb_i2s_top.sv:152` |
| `o_int_i2s` | output | `1` | APB clock | level | custom | Interrupt: int i2s | `rtl/m_vlsit_apb_i2s_top.sv:155` |

Parameters: `PARA_I2S_TX_EN` = 1: transmit unit present (registers, FIFO, engine, serializer, ports); `PARA_I2S_RX_EN` = 1: receive unit present; `PARA_I2S_TX_LINES` = 1: transmit data lines, one FIFO per line; `PARA_I2S_RX_LINES` = 1: receive data lines, one FIFO per line; `PARA_I2S_FIFO_DEPTH` = 16: words of each line FIFO; `PARA_I2S_MAX_SLOTS` = 32: largest number of slots of a frame; `PARA_I2S_FMT_EXT_EN` = 1: left-justified, PCM, TDM and custom frame sync, more than 2 slots; `PARA_I2S_PACK_EN` = 1: 16-bit packing of two samples in one FIFO word; `PARA_I2S_MASTER_EN` = 1: bit clock divider and master role; `PARA_I2S_ONDEM_EN` = 1: on-demand frame start of a master; `PARA_I2S_TRI_EN` = 1: release of masked transmit slots (tri-state); `PARA_I2S_HUNG_EN` = 1: hung clock timer; `PARA_I2S_DMA_EN` = 1: DMA handshake; `PARA_I2S_SYNC_DEPTH` = 2: synchronizer stages of every crossing (the event crossings use two).

### 5.2 `m_vlsit_i2s_regctl`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | `1` | APB clock | clock | APB4 | Clock and reset: clk apb | `rtl/m_vlsit_i2s_regctl.sv:53` |
| `i_rst_n_apb` | input | `1` | asynchronous assertion | reset | APB4 | Clock and reset: rst n apb | `rtl/m_vlsit_i2s_regctl.sv:54` |
| `i_reg_wr_en` | input | `1` | APB clock | pulse | custom | Register events of the CSR: reg wr en | `rtl/m_vlsit_i2s_regctl.sv:57` |
| `i_reg_wr_addr` | input | `[LPARA_ADDR_W-1:0]` | APB clock | bus | custom | Register events of the CSR: reg wr addr | `rtl/m_vlsit_i2s_regctl.sv:58` |
| `i_reg_rd_en` | input | `1` | APB clock | pulse | custom | Register events of the CSR: reg rd en | `rtl/m_vlsit_i2s_regctl.sv:59` |
| `i_reg_rd_addr` | input | `[LPARA_ADDR_W-1:0]` | APB clock | bus | custom | Register events of the CSR: reg rd addr | `rtl/m_vlsit_i2s_regctl.sv:60` |
| `i_tx_wm` | input | `[LPARA_LVL_W-1:0]` | APB clock | bus | custom | Watermarks, enables and synchronized busy flags of the two units: tx wm | `rtl/m_vlsit_i2s_regctl.sv:63` |
| `i_rx_wm` | input | `[LPARA_LVL_W-1:0]` | APB clock | bus | custom | Watermarks, enables and synchronized busy flags of the two units: rx wm | `rtl/m_vlsit_i2s_regctl.sv:64` |
| `i_tx_en` | input | `1` | APB clock | level | custom | Watermarks, enables and synchronized busy flags of the two units: tx en | `rtl/m_vlsit_i2s_regctl.sv:65` |
| `i_rx_en` | input | `1` | APB clock | level | custom | Watermarks, enables and synchronized busy flags of the two units: rx en | `rtl/m_vlsit_i2s_regctl.sv:66` |
| `i_tx_busy_s` | input | `1` | APB clock | level | custom | Watermarks, enables and synchronized busy flags of the two units: tx busy s | `rtl/m_vlsit_i2s_regctl.sv:67` |
| `i_rx_busy_s` | input | `1` | APB clock | level | custom | Watermarks, enables and synchronized busy flags of the two units: rx busy s | `rtl/m_vlsit_i2s_regctl.sv:68` |
| `o_tx_wm_cond` | output | `1` | APB clock | level | custom | Watermarks, enables and synchronized busy flags of the two units: tx wm cond | `rtl/m_vlsit_i2s_regctl.sv:69` |
| `o_rx_wm_cond` | output | `1` | APB clock | level | custom | Watermarks, enables and synchronized busy flags of the two units: rx wm cond | `rtl/m_vlsit_i2s_regctl.sv:70` |
| `o_tx_busy` | output | `1` | APB clock | level | custom | Watermarks, enables and synchronized busy flags of the two units: tx busy | `rtl/m_vlsit_i2s_regctl.sv:71` |
| `o_rx_busy` | output | `1` | APB clock | level | custom | Watermarks, enables and synchronized busy flags of the two units: rx busy | `rtl/m_vlsit_i2s_regctl.sv:72` |
| `i_glob_srst` | input | `1` | APB clock | level | custom | Self-clearing control bits of the CSR and their hardware clear: glob srst | `rtl/m_vlsit_i2s_regctl.sv:75` |
| `i_tx_srst` | input | `1` | APB clock | level | custom | Self-clearing control bits of the CSR and their hardware clear: tx srst | `rtl/m_vlsit_i2s_regctl.sv:76` |
| `i_tx_flush` | input | `1` | APB clock | pulse | custom | Self-clearing control bits of the CSR and their hardware clear: tx flush | `rtl/m_vlsit_i2s_regctl.sv:77` |
| `i_rx_srst` | input | `1` | APB clock | level | custom | Self-clearing control bits of the CSR and their hardware clear: rx srst | `rtl/m_vlsit_i2s_regctl.sv:78` |
| `i_rx_flush` | input | `1` | APB clock | pulse | custom | Self-clearing control bits of the CSR and their hardware clear: rx flush | `rtl/m_vlsit_i2s_regctl.sv:79` |
| `o_hw_clr_glob_srst` | output | `1` | APB clock | pulse | custom | Self-clearing control bits of the CSR and their hardware clear: hw clr glob srst | `rtl/m_vlsit_i2s_regctl.sv:80` |
| `o_hw_clr_tx_srst` | output | `1` | APB clock | pulse | custom | Self-clearing control bits of the CSR and their hardware clear: hw clr tx srst | `rtl/m_vlsit_i2s_regctl.sv:81` |
| `o_hw_clr_tx_flush` | output | `1` | APB clock | pulse | custom | Self-clearing control bits of the CSR and their hardware clear: hw clr tx flush | `rtl/m_vlsit_i2s_regctl.sv:82` |
| `o_hw_clr_rx_srst` | output | `1` | APB clock | pulse | custom | Self-clearing control bits of the CSR and their hardware clear: hw clr rx srst | `rtl/m_vlsit_i2s_regctl.sv:83` |
| `o_hw_clr_rx_flush` | output | `1` | APB clock | pulse | custom | Self-clearing control bits of the CSR and their hardware clear: hw clr rx flush | `rtl/m_vlsit_i2s_regctl.sv:84` |
| `o_hw_clr_tx_data` | output | `1` | APB clock | pulse | custom | Self-clearing control bits of the CSR and their hardware clear: hw clr tx data | `rtl/m_vlsit_i2s_regctl.sv:85` |
| `i_tx_full` | input | `[PARA_I2S_TX_LINES-1:0]` | APB clock | bus | custom | Transmit FIFO interface: tx full | `rtl/m_vlsit_i2s_regctl.sv:88` |
| `i_tx_level` | input | `[LPARA_LVL_W-1:0]` | APB clock | bus | custom | Transmit FIFO interface: tx level | `rtl/m_vlsit_i2s_regctl.sv:89` |
| `i_tx_flush_done` | input | `1` | APB clock | pulse | custom | Transmit FIFO interface: tx flush done | `rtl/m_vlsit_i2s_regctl.sv:90` |
| `o_tx_wr_en` | output | `[PARA_I2S_TX_LINES-1:0]` | APB clock | bus | custom | Transmit FIFO interface: tx wr en | `rtl/m_vlsit_i2s_regctl.sv:91` |
| `o_tx_flush_req` | output | `1` | APB clock | pulse | custom | Transmit FIFO interface: tx flush req | `rtl/m_vlsit_i2s_regctl.sv:92` |
| `o_tx_srst_req` | output | `1` | APB clock | pulse | custom | Transmit FIFO interface: tx srst req | `rtl/m_vlsit_i2s_regctl.sv:93` |
| `o_tx_flag_clr` | output | `1` | APB clock | pulse | custom | Transmit FIFO interface: tx flag clr | `rtl/m_vlsit_i2s_regctl.sv:94` |
| `o_tx_level` | output | `[LPARA_LVL_W-1:0]` | APB clock | bus | custom | Transmit FIFO interface: tx level | `rtl/m_vlsit_i2s_regctl.sv:95` |
| `o_tx_empty` | output | `1` | APB clock | level | custom | Transmit FIFO interface: tx empty | `rtl/m_vlsit_i2s_regctl.sv:96` |
| `o_tx_full` | output | `1` | APB clock | level | custom | Transmit FIFO interface: tx full | `rtl/m_vlsit_i2s_regctl.sv:97` |
| `i_rx_rdata` | input | `[PARA_I2S_RX_LINES*LPARA_WORD_W-1:0]` | APB clock | bus | custom | Receive FIFO interface: rx rdata | `rtl/m_vlsit_i2s_regctl.sv:100` |
| `i_rx_empty` | input | `[PARA_I2S_RX_LINES-1:0]` | APB clock | bus | custom | Receive FIFO interface: rx empty | `rtl/m_vlsit_i2s_regctl.sv:101` |
| `i_rx_level` | input | `[LPARA_LVL_W-1:0]` | APB clock | bus | custom | Receive FIFO interface: rx level | `rtl/m_vlsit_i2s_regctl.sv:102` |
| `i_rx_flush_done` | input | `1` | APB clock | pulse | custom | Receive FIFO interface: rx flush done | `rtl/m_vlsit_i2s_regctl.sv:103` |
| `o_rx_rd_en` | output | `[PARA_I2S_RX_LINES-1:0]` | APB clock | bus | custom | Receive FIFO interface: rx rd en | `rtl/m_vlsit_i2s_regctl.sv:104` |
| `o_rx_data` | output | `[LPARA_WORD_W-1:0]` | APB clock | bus | custom | Receive FIFO interface: rx data | `rtl/m_vlsit_i2s_regctl.sv:105` |
| `o_rx_flush_req` | output | `1` | APB clock | pulse | custom | Receive FIFO interface: rx flush req | `rtl/m_vlsit_i2s_regctl.sv:106` |
| `o_rx_srst_req` | output | `1` | APB clock | pulse | custom | Receive FIFO interface: rx srst req | `rtl/m_vlsit_i2s_regctl.sv:107` |
| `o_rx_flag_clr` | output | `1` | APB clock | pulse | custom | Receive FIFO interface: rx flag clr | `rtl/m_vlsit_i2s_regctl.sv:108` |
| `o_rx_level` | output | `[LPARA_LVL_W-1:0]` | APB clock | bus | custom | Receive FIFO interface: rx level | `rtl/m_vlsit_i2s_regctl.sv:109` |
| `o_rx_empty` | output | `1` | APB clock | level | custom | Receive FIFO interface: rx empty | `rtl/m_vlsit_i2s_regctl.sv:110` |
| `o_rx_full` | output | `1` | APB clock | level | custom | Receive FIFO interface: rx full | `rtl/m_vlsit_i2s_regctl.sv:111` |

Parameters: `PARA_I2S_TX_EN` = 1: transmit unit present; `PARA_I2S_RX_EN` = 1: receive unit present; `PARA_I2S_TX_LINES` = 1: transmit data lines; `PARA_I2S_RX_LINES` = 1: receive data lines; `PARA_I2S_FIFO_DEPTH` = 16: words of each line FIFO. Sets the capacity of the logical FIFO.

### 5.3 `m_vlsit_i2s_irq`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | `1` | APB clock | clock | APB4 | Clock and reset: clk apb | `rtl/m_vlsit_i2s_irq.sv:27` |
| `i_rst_n_apb` | input | `1` | asynchronous assertion | reset | APB4 | Clock and reset: rst n apb | `rtl/m_vlsit_i2s_irq.sv:28` |
| `i_tx_wm_cond` | input | `1` | APB clock | level | custom | Causes: level conditions of the watermarks, the transmit write overrun, and the event pulses of the two units (underrun or overrun, sync error, hung clock, frame done) with the selector of the frame-done unit: tx wm cond | `rtl/m_vlsit_i2s_irq.sv:33` |
| `i_rx_wm_cond` | input | `1` | APB clock | level | custom | Causes: level conditions of the watermarks, the transmit write overrun, and the event pulses of the two units (underrun or overrun, sync error, hung clock, frame done) with the selector of the frame-done unit: rx wm cond | `rtl/m_vlsit_i2s_irq.sv:34` |
| `i_tx_ovr` | input | `1` | APB clock | pulse | custom | Causes: level conditions of the watermarks, the transmit write overrun, and the event pulses of the two units (underrun or overrun, sync error, hung clock, frame done) with the selector of the frame-done unit: tx ovr | `rtl/m_vlsit_i2s_irq.sv:35` |
| `i_ev_tx` | input | `[3:0]` | APB clock | bus | custom | Causes: level conditions of the watermarks, the transmit write overrun, and the event pulses of the two units (underrun or overrun, sync error, hung clock, frame done) with the selector of the frame-done unit: ev tx | `rtl/m_vlsit_i2s_irq.sv:36` |
| `i_ev_rx` | input | `[3:0]` | APB clock | bus | custom | Causes: level conditions of the watermarks, the transmit write overrun, and the event pulses of the two units (underrun or overrun, sync error, hung clock, frame done) with the selector of the frame-done unit: ev rx | `rtl/m_vlsit_i2s_irq.sv:37` |
| `i_frm_sel` | input | `1` | APB clock | level | custom | Causes: level conditions of the watermarks, the transmit write overrun, and the event pulses of the two units (underrun or overrun, sync error, hung clock, frame done) with the selector of the frame-done unit: frm sel | `rtl/m_vlsit_i2s_irq.sv:38` |
| `i_en` | input | `[PARA_I2S_IRQ_N-1:0]` | APB clock | bus | custom | Register fields of the four interrupt registers: en | `rtl/m_vlsit_i2s_irq.sv:41` |
| `i_inj` | input | `[PARA_I2S_IRQ_N-1:0]` | APB clock | bus | custom | Register fields of the four interrupt registers: inj | `rtl/m_vlsit_i2s_irq.sv:42` |
| `o_raw_we` | output | `[PARA_I2S_IRQ_N-1:0]` | APB clock | bus | custom | Hardware load of the raw bits and masked status: raw we | `rtl/m_vlsit_i2s_irq.sv:45` |
| `o_raw_wdata` | output | `[PARA_I2S_IRQ_N-1:0]` | APB clock | bus | custom | Hardware load of the raw bits and masked status: raw wdata | `rtl/m_vlsit_i2s_irq.sv:46` |
| `i_raw` | input | `[PARA_I2S_IRQ_N-1:0]` | APB clock | bus | custom | Hardware load of the raw bits and masked status: raw | `rtl/m_vlsit_i2s_irq.sv:47` |
| `o_sts` | output | `[PARA_I2S_IRQ_N-1:0]` | APB clock | bus | custom | Hardware load of the raw bits and masked status: sts | `rtl/m_vlsit_i2s_irq.sv:48` |
| `o_irq_any` | output | `1` | APB clock | level | custom | Interrupt outputs: registered pin and live flag of the global status register: irq any | `rtl/m_vlsit_i2s_irq.sv:51` |
| `o_int` | output | `1` | APB clock | level | custom | Interrupt outputs: registered pin and live flag of the global status register: int | `rtl/m_vlsit_i2s_irq.sv:52` |

Parameters: `PARA_I2S_IRQ_N` = 8: number of interrupt causes. Fixed by the register map.

### 5.4 `m_vlsit_i2s_cfgsync`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | `1` | APB clock | clock | APB4 | APB clock domain: clock and reset: clk apb | `rtl/m_vlsit_i2s_cfgsync.sv:37` |
| `i_rst_n_apb` | input | `1` | asynchronous assertion | reset | APB4 | APB clock domain: clock and reset: rst n apb | `rtl/m_vlsit_i2s_cfgsync.sv:38` |
| `i_en` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: en | `rtl/m_vlsit_i2s_cfgsync.sv:41` |
| `i_role` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: role | `rtl/m_vlsit_i2s_cfgsync.sv:42` |
| `i_shr` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: shr | `rtl/m_vlsit_i2s_cfgsync.sv:43` |
| `i_shr_block` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: shr block | `rtl/m_vlsit_i2s_cfgsync.sv:44` |
| `i_ondem` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: ondem | `rtl/m_vlsit_i2s_cfgsync.sv:45` |
| `i_auto` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: auto | `rtl/m_vlsit_i2s_cfgsync.sv:46` |
| `i_tri` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: tri | `rtl/m_vlsit_i2s_cfgsync.sv:47` |
| `i_fmt` | input | `[2:0]` | APB clock | bus | custom | APB clock domain: configuration fields of the unit: fmt | `rtl/m_vlsit_i2s_cfgsync.sv:48` |
| `i_align` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: align | `rtl/m_vlsit_i2s_cfgsync.sv:49` |
| `i_pack` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: pack | `rtl/m_vlsit_i2s_cfgsync.sv:50` |
| `i_nslot` | input | `[5:0]` | APB clock | bus | custom | APB clock domain: configuration fields of the unit: nslot | `rtl/m_vlsit_i2s_cfgsync.sv:51` |
| `i_slot_w` | input | `[5:0]` | APB clock | bus | custom | APB clock domain: configuration fields of the unit: slot w | `rtl/m_vlsit_i2s_cfgsync.sv:52` |
| `i_data_w` | input | `[5:0]` | APB clock | bus | custom | APB clock domain: configuration fields of the unit: data w | `rtl/m_vlsit_i2s_cfgsync.sv:53` |
| `i_sync_w` | input | `[5:0]` | APB clock | bus | custom | APB clock domain: configuration fields of the unit: sync w | `rtl/m_vlsit_i2s_cfgsync.sv:54` |
| `i_fsp` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: fsp | `rtl/m_vlsit_i2s_cfgsync.sv:55` |
| `i_fse` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: fse | `rtl/m_vlsit_i2s_cfgsync.sv:56` |
| `i_bpol` | input | `1` | APB clock | level | custom | APB clock domain: configuration fields of the unit: bpol | `rtl/m_vlsit_i2s_cfgsync.sv:57` |
| `i_div` | input | `[15:0]` | APB clock | bus | custom | APB clock domain: configuration fields of the unit: div | `rtl/m_vlsit_i2s_cfgsync.sv:58` |
| `i_tmo` | input | `[15:0]` | APB clock | bus | custom | APB clock domain: configuration fields of the unit: tmo | `rtl/m_vlsit_i2s_cfgsync.sv:59` |
| `i_mask` | input | `[31:0]` | APB clock | bus | custom | APB clock domain: configuration fields of the unit: mask | `rtl/m_vlsit_i2s_cfgsync.sv:60` |
| `i_flush_req` | input | `1` | APB clock | pulse | custom | APB clock domain: requests, flag clear, events and busy: flush req | `rtl/m_vlsit_i2s_cfgsync.sv:63` |
| `i_srst_req` | input | `1` | APB clock | pulse | custom | APB clock domain: requests, flag clear, events and busy: srst req | `rtl/m_vlsit_i2s_cfgsync.sv:64` |
| `i_flag_clr` | input | `1` | APB clock | pulse | custom | APB clock domain: requests, flag clear, events and busy: flag clr | `rtl/m_vlsit_i2s_cfgsync.sv:65` |
| `o_flag_we` | output | `[1:0]` | APB clock | bus | custom | APB clock domain: requests, flag clear, events and busy: flag we | `rtl/m_vlsit_i2s_cfgsync.sv:66` |
| `o_flag_wdata` | output | `[1:0]` | APB clock | bus | custom | APB clock domain: requests, flag clear, events and busy: flag wdata | `rtl/m_vlsit_i2s_cfgsync.sv:67` |
| `o_ev_apb` | output | `[3:0]` | APB clock | bus | APB4 | APB clock domain: requests, flag clear, events and busy: ev apb | `rtl/m_vlsit_i2s_cfgsync.sv:68` |
| `o_busy` | output | `1` | APB clock | level | custom | APB clock domain: requests, flag clear, events and busy: busy | `rtl/m_vlsit_i2s_cfgsync.sv:69` |
| `i_clk_mclk` | input | `1` | master clock | clock | custom | Master clock domain: clock and reset: clk mclk | `rtl/m_vlsit_i2s_cfgsync.sv:72` |
| `i_rst_n_mclk` | input | `1` | asynchronous assertion | reset | custom | Master clock domain: clock and reset: rst n mclk | `rtl/m_vlsit_i2s_cfgsync.sv:73` |
| `o_en_s` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: en s | `rtl/m_vlsit_i2s_cfgsync.sv:76` |
| `o_flush_ev` | output | `1` | master clock | pulse | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: flush ev | `rtl/m_vlsit_i2s_cfgsync.sv:77` |
| `o_srst_ev` | output | `1` | master clock | pulse | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: srst ev | `rtl/m_vlsit_i2s_cfgsync.sv:78` |
| `i_ev_mclk` | input | `[3:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: ev mclk | `rtl/m_vlsit_i2s_cfgsync.sv:79` |
| `i_busy_mclk` | input | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: busy mclk | `rtl/m_vlsit_i2s_cfgsync.sv:80` |
| `o_snap_valid` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: snap valid | `rtl/m_vlsit_i2s_cfgsync.sv:81` |
| `i_snap_take` | input | `1` | master clock | pulse | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: snap take | `rtl/m_vlsit_i2s_cfgsync.sv:82` |
| `o_mask_valid` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: mask valid | `rtl/m_vlsit_i2s_cfgsync.sv:83` |
| `i_mask_take` | input | `1` | master clock | pulse | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: mask take | `rtl/m_vlsit_i2s_cfgsync.sv:84` |
| `o_cfg_role` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg role | `rtl/m_vlsit_i2s_cfgsync.sv:85` |
| `o_cfg_shr` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg shr | `rtl/m_vlsit_i2s_cfgsync.sv:86` |
| `o_cfg_ondem` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg ondem | `rtl/m_vlsit_i2s_cfgsync.sv:87` |
| `o_cfg_auto` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg auto | `rtl/m_vlsit_i2s_cfgsync.sv:88` |
| `o_cfg_tri` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg tri | `rtl/m_vlsit_i2s_cfgsync.sv:89` |
| `o_cfg_fmt` | output | `[2:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg fmt | `rtl/m_vlsit_i2s_cfgsync.sv:90` |
| `o_cfg_align` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg align | `rtl/m_vlsit_i2s_cfgsync.sv:91` |
| `o_cfg_pack` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg pack | `rtl/m_vlsit_i2s_cfgsync.sv:92` |
| `o_cfg_nslot` | output | `[5:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg nslot | `rtl/m_vlsit_i2s_cfgsync.sv:93` |
| `o_cfg_slot_w` | output | `[5:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg slot w | `rtl/m_vlsit_i2s_cfgsync.sv:94` |
| `o_cfg_data_w` | output | `[5:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg data w | `rtl/m_vlsit_i2s_cfgsync.sv:95` |
| `o_cfg_sync_w` | output | `[5:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg sync w | `rtl/m_vlsit_i2s_cfgsync.sv:96` |
| `o_cfg_fsp` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg fsp | `rtl/m_vlsit_i2s_cfgsync.sv:97` |
| `o_cfg_fse` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg fse | `rtl/m_vlsit_i2s_cfgsync.sv:98` |
| `o_cfg_bpol` | output | `1` | master clock | level | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg bpol | `rtl/m_vlsit_i2s_cfgsync.sv:99` |
| `o_cfg_div` | output | `[15:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg div | `rtl/m_vlsit_i2s_cfgsync.sv:100` |
| `o_cfg_tmo` | output | `[15:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg tmo | `rtl/m_vlsit_i2s_cfgsync.sv:101` |
| `o_cfg_mask` | output | `[31:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: cfg mask | `rtl/m_vlsit_i2s_cfgsync.sv:102` |
| `o_mask_data` | output | `[31:0]` | master clock | bus | custom | Master clock domain: requests, level and snapshot handshake with the frame engine: mask data | `rtl/m_vlsit_i2s_cfgsync.sv:103` |

Parameters: `PARA_I2S_SYNC_DEPTH` = 2: synchronizer stages of the handshake and level crossings (cell type.

### 5.5 `m_vlsit_i2s_txfifo`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | `1` | APB clock | clock | APB4 | APB clock domain: write side: clk apb | `rtl/m_vlsit_i2s_txfifo.sv:39` |
| `i_rst_n_apb` | input | `1` | asynchronous assertion | reset | APB4 | APB clock domain: write side: rst n apb | `rtl/m_vlsit_i2s_txfifo.sv:40` |
| `i_wr_en` | input | `[PARA_I2S_LINES-1:0]` | APB clock | bus | custom | APB clock domain: write side: wr en | `rtl/m_vlsit_i2s_txfifo.sv:41` |
| `i_wr_data` | input | `[LPARA_WORD_W-1:0]` | APB clock | bus | custom | APB clock domain: write side: wr data | `rtl/m_vlsit_i2s_txfifo.sv:42` |
| `o_full` | output | `[PARA_I2S_LINES-1:0]` | APB clock | bus | custom | APB clock domain: write side: full | `rtl/m_vlsit_i2s_txfifo.sv:43` |
| `o_overflow` | output | `1` | APB clock | pulse | custom | APB clock domain: write side: overflow | `rtl/m_vlsit_i2s_txfifo.sv:44` |
| `i_flush` | input | `1` | APB clock | pulse | custom | APB clock domain: write side: flush | `rtl/m_vlsit_i2s_txfifo.sv:45` |
| `o_flush_done` | output | `1` | APB clock | pulse | custom | APB clock domain: write side: flush done | `rtl/m_vlsit_i2s_txfifo.sv:46` |
| `o_level` | output | `[LPARA_CNT_W-1:0]` | APB clock | bus | custom | APB clock domain: write side: level | `rtl/m_vlsit_i2s_txfifo.sv:47` |
| `i_clk_mclk` | input | `1` | master clock | clock | custom | Master clock domain: read side: clk mclk | `rtl/m_vlsit_i2s_txfifo.sv:50` |
| `i_rst_n_mclk` | input | `1` | asynchronous assertion | reset | custom | Master clock domain: read side: rst n mclk | `rtl/m_vlsit_i2s_txfifo.sv:51` |
| `i_rd_en` | input | `[PARA_I2S_LINES-1:0]` | master clock | bus | custom | Master clock domain: read side: rd en | `rtl/m_vlsit_i2s_txfifo.sv:52` |
| `i_pop_slot` | input | `1` | master clock | pulse | custom | Master clock domain: read side: pop slot | `rtl/m_vlsit_i2s_txfifo.sv:53` |
| `i_words_pf` | input | `[5:0]` | master clock | bus | custom | Master clock domain: read side: words pf | `rtl/m_vlsit_i2s_txfifo.sv:54` |
| `o_rd_data` | output | `[PARA_I2S_LINES*LPARA_WORD_W-1:0]` | master clock | bus | custom | Master clock domain: read side: rd data | `rtl/m_vlsit_i2s_txfifo.sv:55` |
| `o_rd_empty` | output | `[PARA_I2S_LINES-1:0]` | master clock | bus | custom | Master clock domain: read side: rd empty | `rtl/m_vlsit_i2s_txfifo.sv:56` |
| `o_rd_ready` | output | `1` | master clock | level | custom | Master clock domain: read side: rd ready | `rtl/m_vlsit_i2s_txfifo.sv:57` |

Parameters: `PARA_I2S_LINES` = 1: number of data lines of the unit, one FIFO per line; `PARA_I2S_FIFO_DEPTH` = 16: words of each line FIFO; `PARA_I2S_SYNC_DEPTH` = 2: synchronizer stages of the pointer and count crossings.

### 5.6 `m_vlsit_i2s_rxfifo`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_mclk` | input | `1` | master clock | clock | custom | Master clock domain: write side: clk mclk | `rtl/m_vlsit_i2s_rxfifo.sv:41` |
| `i_rst_n_mclk` | input | `1` | asynchronous assertion | reset | custom | Master clock domain: write side: rst n mclk | `rtl/m_vlsit_i2s_rxfifo.sv:42` |
| `i_wr_en` | input | `[PARA_I2S_LINES-1:0]` | master clock | bus | custom | Master clock domain: write side: wr en | `rtl/m_vlsit_i2s_rxfifo.sv:43` |
| `i_wr_data` | input | `[PARA_I2S_LINES*LPARA_WORD_W-1:0]` | master clock | bus | custom | Master clock domain: write side: wr data | `rtl/m_vlsit_i2s_rxfifo.sv:44` |
| `i_flush` | input | `1` | master clock | pulse | custom | Master clock domain: write side: flush | `rtl/m_vlsit_i2s_rxfifo.sv:45` |
| `i_words_pf` | input | `[5:0]` | master clock | bus | custom | Master clock domain: write side: words pf | `rtl/m_vlsit_i2s_rxfifo.sv:46` |
| `o_wr_full` | output | `[PARA_I2S_LINES-1:0]` | master clock | bus | custom | Master clock domain: write side: wr full | `rtl/m_vlsit_i2s_rxfifo.sv:47` |
| `o_wr_room` | output | `1` | master clock | level | custom | Master clock domain: write side: wr room | `rtl/m_vlsit_i2s_rxfifo.sv:48` |
| `i_clk_apb` | input | `1` | APB clock | clock | APB4 | APB clock domain: read side: clk apb | `rtl/m_vlsit_i2s_rxfifo.sv:51` |
| `i_rst_n_apb` | input | `1` | asynchronous assertion | reset | APB4 | APB clock domain: read side: rst n apb | `rtl/m_vlsit_i2s_rxfifo.sv:52` |
| `i_rd_en` | input | `[PARA_I2S_LINES-1:0]` | APB clock | bus | custom | APB clock domain: read side: rd en | `rtl/m_vlsit_i2s_rxfifo.sv:53` |
| `o_rd_data` | output | `[PARA_I2S_LINES*LPARA_WORD_W-1:0]` | APB clock | bus | custom | APB clock domain: read side: rd data | `rtl/m_vlsit_i2s_rxfifo.sv:54` |
| `o_rd_empty` | output | `[PARA_I2S_LINES-1:0]` | APB clock | bus | custom | APB clock domain: read side: rd empty | `rtl/m_vlsit_i2s_rxfifo.sv:55` |
| `o_flush_done` | output | `1` | APB clock | pulse | custom | APB clock domain: read side: flush done | `rtl/m_vlsit_i2s_rxfifo.sv:56` |
| `o_level` | output | `[LPARA_CNT_W-1:0]` | APB clock | bus | custom | APB clock domain: read side: level | `rtl/m_vlsit_i2s_rxfifo.sv:57` |

Parameters: `PARA_I2S_LINES` = 1: number of data lines of the unit, one FIFO per line; `PARA_I2S_FIFO_DEPTH` = 16: words of each line FIFO; `PARA_I2S_SYNC_DEPTH` = 2: synchronizer stages of the pointer and count crossings.

### 5.7 `m_vlsit_i2s_frame`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_mclk` | input | `1` | master clock | clock | custom | Clock and reset: clk mclk | `rtl/m_vlsit_i2s_frame.sv:70` |
| `i_rst_n_mclk` | input | `1` | asynchronous assertion | reset | custom | Clock and reset: rst n mclk | `rtl/m_vlsit_i2s_frame.sv:71` |
| `i_snap_valid` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: snap valid | `rtl/m_vlsit_i2s_frame.sv:74` |
| `o_snap_take` | output | `1` | master clock | pulse | custom | Snapshot and mask from the configuration crossing, and the take handshake: snap take | `rtl/m_vlsit_i2s_frame.sv:75` |
| `i_mask_valid` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: mask valid | `rtl/m_vlsit_i2s_frame.sv:76` |
| `o_mask_take` | output | `1` | master clock | pulse | custom | Snapshot and mask from the configuration crossing, and the take handshake: mask take | `rtl/m_vlsit_i2s_frame.sv:77` |
| `i_cfg_role` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg role | `rtl/m_vlsit_i2s_frame.sv:78` |
| `i_cfg_shr` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg shr | `rtl/m_vlsit_i2s_frame.sv:79` |
| `i_cfg_ondem` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg ondem | `rtl/m_vlsit_i2s_frame.sv:80` |
| `i_cfg_auto` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg auto | `rtl/m_vlsit_i2s_frame.sv:81` |
| `i_cfg_tri` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg tri | `rtl/m_vlsit_i2s_frame.sv:82` |
| `i_cfg_fmt` | input | `[2:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg fmt | `rtl/m_vlsit_i2s_frame.sv:83` |
| `i_cfg_align` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg align | `rtl/m_vlsit_i2s_frame.sv:84` |
| `i_cfg_pack` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg pack | `rtl/m_vlsit_i2s_frame.sv:85` |
| `i_cfg_nslot` | input | `[5:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg nslot | `rtl/m_vlsit_i2s_frame.sv:86` |
| `i_cfg_slot_w` | input | `[5:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg slot w | `rtl/m_vlsit_i2s_frame.sv:87` |
| `i_cfg_data_w` | input | `[5:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg data w | `rtl/m_vlsit_i2s_frame.sv:88` |
| `i_cfg_sync_w` | input | `[5:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg sync w | `rtl/m_vlsit_i2s_frame.sv:89` |
| `i_cfg_fsp` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg fsp | `rtl/m_vlsit_i2s_frame.sv:90` |
| `i_cfg_fse` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg fse | `rtl/m_vlsit_i2s_frame.sv:91` |
| `i_cfg_bpol` | input | `1` | master clock | level | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg bpol | `rtl/m_vlsit_i2s_frame.sv:92` |
| `i_cfg_div` | input | `[15:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg div | `rtl/m_vlsit_i2s_frame.sv:93` |
| `i_cfg_tmo` | input | `[15:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg tmo | `rtl/m_vlsit_i2s_frame.sv:94` |
| `i_cfg_mask` | input | `[31:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: cfg mask | `rtl/m_vlsit_i2s_frame.sv:95` |
| `i_mask_data` | input | `[31:0]` | master clock | bus | custom | Snapshot and mask from the configuration crossing, and the take handshake: mask data | `rtl/m_vlsit_i2s_frame.sv:96` |
| `i_en` | input | `1` | master clock | level | custom | Run control from the register block (synchronized enable, flush and soft reset events): en | `rtl/m_vlsit_i2s_frame.sv:99` |
| `i_flush_ev` | input | `1` | master clock | pulse | custom | Run control from the register block (synchronized enable, flush and soft reset events): flush ev | `rtl/m_vlsit_i2s_frame.sv:100` |
| `i_srst_ev` | input | `1` | master clock | pulse | custom | Run control from the register block (synchronized enable, flush and soft reset events): srst ev | `rtl/m_vlsit_i2s_frame.sv:101` |
| `i_bclk_pin` | input | `1` | asynchronous pin | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: bclk pin | `rtl/m_vlsit_i2s_frame.sv:104` |
| `i_ws_pin` | input | `1` | asynchronous pin | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: ws pin | `rtl/m_vlsit_i2s_frame.sv:105` |
| `o_bclk` | output | `1` | master clock | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: bclk | `rtl/m_vlsit_i2s_frame.sv:106` |
| `o_bclk_oe` | output | `1` | master clock | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: bclk oe | `rtl/m_vlsit_i2s_frame.sv:107` |
| `o_ws` | output | `1` | master clock | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: ws | `rtl/m_vlsit_i2s_frame.sv:108` |
| `o_ws_oe` | output | `1` | master clock | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: ws oe | `rtl/m_vlsit_i2s_frame.sv:109` |
| `i_oth_bclk` | input | `1` | master clock | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: oth bclk | `rtl/m_vlsit_i2s_frame.sv:110` |
| `i_oth_ws` | input | `1` | master clock | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: oth ws | `rtl/m_vlsit_i2s_frame.sv:111` |
| `o_eff_bclk` | output | `1` | master clock | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: eff bclk | `rtl/m_vlsit_i2s_frame.sv:112` |
| `o_eff_ws` | output | `1` | master clock | level | I2S | Pins: own bit clock and frame sync, and the clock of the other unit for the shared option: eff ws | `rtl/m_vlsit_i2s_frame.sv:113` |
| `i_fifo_ok` | input | `1` | master clock | level | custom | FIFO coordination: ready check of a whole frame and the words per frame of each line: fifo ok | `rtl/m_vlsit_i2s_frame.sv:116` |
| `o_words_pf` | output | `[5:0]` | master clock | bus | custom | FIFO coordination: ready check of a whole frame and the words per frame of each line: words pf | `rtl/m_vlsit_i2s_frame.sv:117` |
| `i_err` | input | `1` | master clock | pulse | custom | Error pulse from the serializer or the deserializer (underrun or overrun): err | `rtl/m_vlsit_i2s_frame.sv:120` |
| `o_data_w` | output | `[5:0]` | master clock | bus | custom | Registered configuration for the serializer and the deserializer: data w | `rtl/m_vlsit_i2s_frame.sv:123` |
| `o_align` | output | `1` | master clock | level | custom | Registered configuration for the serializer and the deserializer: align | `rtl/m_vlsit_i2s_frame.sv:124` |
| `o_pack` | output | `1` | master clock | level | custom | Registered configuration for the serializer and the deserializer: pack | `rtl/m_vlsit_i2s_frame.sv:125` |
| `o_tri` | output | `1` | master clock | level | custom | Registered configuration for the serializer and the deserializer: tri | `rtl/m_vlsit_i2s_frame.sv:126` |
| `o_on` | output | `1` | master clock | level | custom | Registered configuration for the serializer and the deserializer: on | `rtl/m_vlsit_i2s_frame.sv:127` |
| `o_tick_l` | output | `1` | master clock | pulse | custom | Launch description of the next bit (serializer): valid in the cycle of o_tick_l: tick l | `rtl/m_vlsit_i2s_frame.sv:130` |
| `o_nx_active` | output | `1` | master clock | level | custom | Launch description of the next bit (serializer): valid in the cycle of o_tick_l: nx active | `rtl/m_vlsit_i2s_frame.sv:131` |
| `o_nx_slot_start` | output | `1` | master clock | level | custom | Launch description of the next bit (serializer): valid in the cycle of o_tick_l: nx slot start | `rtl/m_vlsit_i2s_frame.sv:132` |
| `o_nx_slot_en` | output | `1` | master clock | level | custom | Launch description of the next bit (serializer): valid in the cycle of o_tick_l: nx slot en | `rtl/m_vlsit_i2s_frame.sv:133` |
| `o_nx_bit_vld` | output | `1` | master clock | level | custom | Launch description of the next bit (serializer): valid in the cycle of o_tick_l: nx bit vld | `rtl/m_vlsit_i2s_frame.sv:134` |
| `o_nx_pack_hi` | output | `1` | master clock | level | custom | Launch description of the next bit (serializer): valid in the cycle of o_tick_l: nx pack hi | `rtl/m_vlsit_i2s_frame.sv:135` |
| `o_tick_s` | output | `1` | master clock | pulse | custom | Sample context of the current bit (deserializer): valid in the cycle of o_tick_s: tick s | `rtl/m_vlsit_i2s_frame.sv:138` |
| `o_smp_active` | output | `1` | master clock | level | custom | Sample context of the current bit (deserializer): valid in the cycle of o_tick_s: smp active | `rtl/m_vlsit_i2s_frame.sv:139` |
| `o_smp_slot_en` | output | `1` | master clock | level | custom | Sample context of the current bit (deserializer): valid in the cycle of o_tick_s: smp slot en | `rtl/m_vlsit_i2s_frame.sv:140` |
| `o_smp_bit_vld` | output | `1` | master clock | level | custom | Sample context of the current bit (deserializer): valid in the cycle of o_tick_s: smp bit vld | `rtl/m_vlsit_i2s_frame.sv:156` |
| `o_smp_last` | output | `1` | master clock | level | custom | Sample context of the current bit (deserializer): valid in the cycle of o_tick_s: smp last | `rtl/m_vlsit_i2s_frame.sv:142` |
| `o_smp_pack_hi` | output | `1` | master clock | level | custom | Sample context of the current bit (deserializer): valid in the cycle of o_tick_s: smp pack hi | `rtl/m_vlsit_i2s_frame.sv:143` |
| `o_ev_sync` | output | `1` | master clock | pulse | custom | Events and status: sync error, hung clock, frame done (one-cycle pulses) and busy: ev sync | `rtl/m_vlsit_i2s_frame.sv:146` |
| `o_ev_hung` | output | `1` | master clock | pulse | custom | Events and status: sync error, hung clock, frame done (one-cycle pulses) and busy: ev hung | `rtl/m_vlsit_i2s_frame.sv:147` |
| `o_ev_frm` | output | `1` | master clock | pulse | custom | Events and status: sync error, hung clock, frame done (one-cycle pulses) and busy: ev frm | `rtl/m_vlsit_i2s_frame.sv:148` |
| `o_busy` | output | `1` | master clock | level | custom | Events and status: sync error, hung clock, frame done (one-cycle pulses) and busy: busy | `rtl/m_vlsit_i2s_frame.sv:149` |

Parameters: `PARA_I2S_SYNC_DEPTH` = 2: synchronizer stages of the pin inputs; also the sample delay of a; `PARA_I2S_MASTER_EN` = 1: bit clock divider and master role built in; `PARA_I2S_FMT_EXT_EN` = 1: formats other than Philips and more than 2 slots built in. With 0 the; `PARA_I2S_PACK_EN` = 1: 16-bit packing built in; `PARA_I2S_ONDEM_EN` = 1: on-demand frame start built in; `PARA_I2S_HUNG_EN` = 1: hung clock timer built in; `PARA_I2S_MAX_SLOTS` = 32: largest number of slots of a frame.

### 5.8 `m_vlsit_i2s_txser`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_mclk` | input | `1` | master clock | clock | custom | Clock and reset: clk mclk | `rtl/m_vlsit_i2s_txser.sv:40` |
| `i_rst_n_mclk` | input | `1` | asynchronous assertion | reset | custom | Clock and reset: rst n mclk | `rtl/m_vlsit_i2s_txser.sv:41` |
| `i_tick_l` | input | `1` | master clock | pulse | custom | Launch description and configuration from the frame engine: tick l | `rtl/m_vlsit_i2s_txser.sv:44` |
| `i_nx_active` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: nx active | `rtl/m_vlsit_i2s_txser.sv:45` |
| `i_nx_slot_start` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: nx slot start | `rtl/m_vlsit_i2s_txser.sv:46` |
| `i_nx_slot_en` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: nx slot en | `rtl/m_vlsit_i2s_txser.sv:47` |
| `i_nx_bit_vld` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: nx bit vld | `rtl/m_vlsit_i2s_txser.sv:48` |
| `i_nx_pack_hi` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: nx pack hi | `rtl/m_vlsit_i2s_txser.sv:49` |
| `i_on` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: on | `rtl/m_vlsit_i2s_txser.sv:50` |
| `i_data_w` | input | `[5:0]` | master clock | bus | custom | Launch description and configuration from the frame engine: data w | `rtl/m_vlsit_i2s_txser.sv:51` |
| `i_align` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: align | `rtl/m_vlsit_i2s_txser.sv:52` |
| `i_pack` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: pack | `rtl/m_vlsit_i2s_txser.sv:53` |
| `i_tri` | input | `1` | master clock | level | custom | Launch description and configuration from the frame engine: tri | `rtl/m_vlsit_i2s_txser.sv:54` |
| `i_rd_data` | input | `[PARA_I2S_LINES*LPARA_WORD_W-1:0]` | master clock | bus | custom | Transmit FIFO read side: rd data | `rtl/m_vlsit_i2s_txser.sv:57` |
| `i_rd_empty` | input | `[PARA_I2S_LINES-1:0]` | master clock | bus | custom | Transmit FIFO read side: rd empty | `rtl/m_vlsit_i2s_txser.sv:58` |
| `o_rd_en` | output | `[PARA_I2S_LINES-1:0]` | master clock | bus | custom | Transmit FIFO read side: rd en | `rtl/m_vlsit_i2s_txser.sv:59` |
| `o_pop_slot` | output | `1` | master clock | pulse | custom | Transmit FIFO read side: pop slot | `rtl/m_vlsit_i2s_txser.sv:60` |
| `o_sdo` | output | `[PARA_I2S_LINES-1:0]` | master clock | bus | I2S | Serial outputs, output enable and the underrun pulse: sdo | `rtl/m_vlsit_i2s_txser.sv:63` |
| `o_sdo_oe` | output | `1` | master clock | level | I2S | Serial outputs, output enable and the underrun pulse: sdo oe | `rtl/m_vlsit_i2s_txser.sv:64` |
| `o_und` | output | `1` | master clock | pulse | custom | Serial outputs, output enable and the underrun pulse: und | `rtl/m_vlsit_i2s_txser.sv:65` |
| `o_und_q` | output | `1` | master clock | pulse | custom | Serial outputs, output enable and the underrun pulse: und q | `rtl/m_vlsit_i2s_txser.sv:66` |

Parameters: `PARA_I2S_LINES` = 1: number of data lines of the unit; `PARA_I2S_PACK_EN` = 1: 16-bit packing built in; `PARA_I2S_TRI_EN` = 1: release of masked slots (tri-state) built in.

### 5.9 `m_vlsit_i2s_rxdes`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_mclk` | input | `1` | master clock | clock | custom | Clock and reset: clk mclk | `rtl/m_vlsit_i2s_rxdes.sv:42` |
| `i_rst_n_mclk` | input | `1` | asynchronous assertion | reset | custom | Clock and reset: rst n mclk | `rtl/m_vlsit_i2s_rxdes.sv:43` |
| `i_sdi` | input | `[PARA_I2S_LINES-1:0]` | asynchronous pin | bus | I2S | Serial inputs (asynchronous): sdi | `rtl/m_vlsit_i2s_rxdes.sv:46` |
| `i_tick_s` | input | `1` | master clock | pulse | custom | Sample context and configuration from the frame engine: tick s | `rtl/m_vlsit_i2s_rxdes.sv:49` |
| `i_smp_active` | input | `1` | master clock | level | custom | Sample context and configuration from the frame engine: smp active | `rtl/m_vlsit_i2s_rxdes.sv:50` |
| `i_smp_slot_en` | input | `1` | master clock | level | custom | Sample context and configuration from the frame engine: smp slot en | `rtl/m_vlsit_i2s_rxdes.sv:51` |
| `i_smp_bit_vld` | input | `1` | master clock | level | custom | Sample context and configuration from the frame engine: smp bit vld | `rtl/m_vlsit_i2s_rxdes.sv:52` |
| `i_smp_last` | input | `1` | master clock | level | custom | Sample context and configuration from the frame engine: smp last | `rtl/m_vlsit_i2s_rxdes.sv:53` |
| `i_smp_pack_hi` | input | `1` | master clock | level | custom | Sample context and configuration from the frame engine: smp pack hi | `rtl/m_vlsit_i2s_rxdes.sv:54` |
| `i_data_w` | input | `[5:0]` | master clock | bus | custom | Sample context and configuration from the frame engine: data w | `rtl/m_vlsit_i2s_rxdes.sv:55` |
| `i_align` | input | `1` | master clock | level | custom | Sample context and configuration from the frame engine: align | `rtl/m_vlsit_i2s_rxdes.sv:56` |
| `i_pack` | input | `1` | master clock | level | custom | Sample context and configuration from the frame engine: pack | `rtl/m_vlsit_i2s_rxdes.sv:57` |
| `i_wr_full` | input | `[PARA_I2S_LINES-1:0]` | master clock | bus | custom | Receive FIFO write side and the overrun pulse: wr full | `rtl/m_vlsit_i2s_rxdes.sv:60` |
| `o_wr_en` | output | `[PARA_I2S_LINES-1:0]` | master clock | bus | custom | Receive FIFO write side and the overrun pulse: wr en | `rtl/m_vlsit_i2s_rxdes.sv:61` |
| `o_wr_data` | output | `[PARA_I2S_LINES*LPARA_WORD_W-1:0]` | master clock | bus | custom | Receive FIFO write side and the overrun pulse: wr data | `rtl/m_vlsit_i2s_rxdes.sv:62` |
| `o_ovr` | output | `1` | master clock | pulse | custom | Receive FIFO write side and the overrun pulse: ovr | `rtl/m_vlsit_i2s_rxdes.sv:63` |
| `o_ovr_q` | output | `1` | master clock | pulse | custom | Receive FIFO write side and the overrun pulse: ovr q | `rtl/m_vlsit_i2s_rxdes.sv:64` |

Parameters: `PARA_I2S_LINES` = 1: number of data lines of the unit; `PARA_I2S_PACK_EN` = 1: 16-bit packing built in; `PARA_I2S_SYNC_DEPTH` = 2: synchronizer stages of the serial inputs (cell type of the library.

### 5.10 `m_vlsit_i2s_dmahs`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | `1` | APB clock | clock | APB4 | Clock and reset: clk apb | `rtl/m_vlsit_i2s_dmahs.sv:20` |
| `i_rst_n_apb` | input | `1` | asynchronous assertion | reset | APB4 | Clock and reset: rst n apb | `rtl/m_vlsit_i2s_dmahs.sv:21` |
| `i_dma_en` | input | `1` | APB clock | level | custom request and acknowledge | Enable and conditions from the register fields and the FIFO level: dma en | `rtl/m_vlsit_i2s_dmahs.sv:24` |
| `i_wm_cond` | input | `1` | APB clock | level | custom | Enable and conditions from the register fields and the FIFO level: wm cond | `rtl/m_vlsit_i2s_dmahs.sv:25` |
| `i_one_cond` | input | `1` | APB clock | level | custom | Enable and conditions from the register fields and the FIFO level: one cond | `rtl/m_vlsit_i2s_dmahs.sv:26` |
| `i_dma_ack` | input | `1` | APB clock | level | custom request and acknowledge | Handshake with the DMA controller: dma ack | `rtl/m_vlsit_i2s_dmahs.sv:29` |
| `o_dma_req` | output | `1` | APB clock | level | custom request and acknowledge | Handshake with the DMA controller: dma req | `rtl/m_vlsit_i2s_dmahs.sv:30` |
| `o_dma_single` | output | `1` | APB clock | level | custom request and acknowledge | Handshake with the DMA controller: dma single | `rtl/m_vlsit_i2s_dmahs.sv:31` |

Parameters: none.

### 5.11 `m_vlsit_csr_i2s`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | `1` | APB clock | clock | APB4 | APB clock and reset: clk apb | `rtl/csr/m_vlsit_csr_i2s.sv:52` |
| `i_rst_n_apb` | input | `1` | asynchronous assertion | reset | APB4 | APB clock and reset: rst n apb | `rtl/csr/m_vlsit_csr_i2s.sv:53` |
| `i_clk_reg` | input | `1` | APB clock | clock | generated register port | Register clock and reset (used only in asynchronous mode): clk reg | `rtl/csr/m_vlsit_csr_i2s.sv:56` |
| `i_rst_n_reg` | input | `1` | asynchronous assertion | reset | generated register port | Register clock and reset (used only in asynchronous mode): rst n reg | `rtl/csr/m_vlsit_csr_i2s.sv:57` |
| `i_apb_psel` | input | `1` | APB clock | level | APB4 | APB slave interface: apb psel | `rtl/csr/m_vlsit_csr_i2s.sv:60` |
| `i_apb_penable` | input | `1` | APB clock | level | APB4 | APB slave interface: apb penable | `rtl/csr/m_vlsit_csr_i2s.sv:61` |
| `i_apb_pwrite` | input | `1` | APB clock | level | APB4 | APB slave interface: apb pwrite | `rtl/csr/m_vlsit_csr_i2s.sv:62` |
| `i_apb_paddr` | input | `[LPARA_ADDR_W-1:0]` | APB clock | bus | APB4 | APB slave interface: apb paddr | `rtl/csr/m_vlsit_csr_i2s.sv:63` |
| `i_apb_pwdata` | input | `[LPARA_DATA_W-1:0]` | APB clock | bus | APB4 | APB slave interface: apb pwdata | `rtl/csr/m_vlsit_csr_i2s.sv:64` |
| `i_apb_pstrb` | input | `[LPARA_STRB_W-1:0]` | APB clock | bus | APB4 | APB slave interface: apb pstrb | `rtl/csr/m_vlsit_csr_i2s.sv:65` |
| `i_apb_pprot` | input | `[2:0]` | APB clock | bus | APB4 | APB slave interface: apb pprot | `rtl/csr/m_vlsit_csr_i2s.sv:66` |
| `o_apb_pready` | output | `1` | APB clock | level | APB4 | APB slave interface: apb pready | `rtl/csr/m_vlsit_csr_i2s.sv:67` |
| `o_apb_pslverr` | output | `1` | APB clock | level | APB4 | APB slave interface: apb pslverr | `rtl/csr/m_vlsit_csr_i2s.sv:68` |
| `o_apb_prdata` | output | `[LPARA_DATA_W-1:0]` | APB clock | bus | APB4 | APB slave interface: apb prdata | `rtl/csr/m_vlsit_csr_i2s.sv:69` |
| `i_protect_en` | input | `1` | APB clock | level | generated register port | Access check control: protect en | `rtl/csr/m_vlsit_csr_i2s.sv:72` |
| `i_slverr_en` | input | `1` | APB clock | level | generated register port | Access check control: slverr en | `rtl/csr/m_vlsit_csr_i2s.sv:73` |
| `o_reg_rd_en` | output | `1` | APB clock | pulse | generated register port | Register transaction event sideband: reg rd en | `rtl/csr/m_vlsit_csr_i2s.sv:76` |
| `o_reg_rd_addr` | output | `[LPARA_ADDR_W-1:0]` | APB clock | bus | generated register port | Register transaction event sideband: reg rd addr | `rtl/csr/m_vlsit_csr_i2s.sv:77` |
| `o_reg_wr_en` | output | `1` | APB clock | pulse | generated register port | Register transaction event sideband: reg wr en | `rtl/csr/m_vlsit_csr_i2s.sv:78` |
| `o_reg_wr_addr` | output | `[LPARA_ADDR_W-1:0]` | APB clock | bus | generated register port | Register transaction event sideband: reg wr addr | `rtl/csr/m_vlsit_csr_i2s.sv:79` |
| `i_i2s_version_major` | input | `[15:0]` | APB clock | bus | generated register port | Register i2s_version: i2s version major | `rtl/csr/m_vlsit_csr_i2s.sv:82` |
| `i_i2s_version_minor` | input | `[15:0]` | APB clock | bus | generated register port | Register i2s_version: i2s version minor | `rtl/csr/m_vlsit_csr_i2s.sv:83` |
| `i_i2s_cap_fmt_ext` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap fmt ext | `rtl/csr/m_vlsit_csr_i2s.sv:86` |
| `i_i2s_cap_dma` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap dma | `rtl/csr/m_vlsit_csr_i2s.sv:87` |
| `i_i2s_cap_hung` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap hung | `rtl/csr/m_vlsit_csr_i2s.sv:88` |
| `i_i2s_cap_tri` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap tri | `rtl/csr/m_vlsit_csr_i2s.sv:89` |
| `i_i2s_cap_ondem` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap ondem | `rtl/csr/m_vlsit_csr_i2s.sv:90` |
| `i_i2s_cap_div` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap div | `rtl/csr/m_vlsit_csr_i2s.sv:91` |
| `i_i2s_cap_pack` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap pack | `rtl/csr/m_vlsit_csr_i2s.sv:92` |
| `i_i2s_cap_max_slot` | input | `[5:0]` | APB clock | bus | generated register port | Register i2s_cap: i2s cap max slot | `rtl/csr/m_vlsit_csr_i2s.sv:93` |
| `i_i2s_cap_depth_l2` | input | `[3:0]` | APB clock | bus | generated register port | Register i2s_cap: i2s cap depth l2 | `rtl/csr/m_vlsit_csr_i2s.sv:94` |
| `i_i2s_cap_rx_lines` | input | `[2:0]` | APB clock | bus | generated register port | Register i2s_cap: i2s cap rx lines | `rtl/csr/m_vlsit_csr_i2s.sv:95` |
| `i_i2s_cap_tx_lines` | input | `[2:0]` | APB clock | bus | generated register port | Register i2s_cap: i2s cap tx lines | `rtl/csr/m_vlsit_csr_i2s.sv:96` |
| `i_i2s_cap_rx_pres` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap rx pres | `rtl/csr/m_vlsit_csr_i2s.sv:97` |
| `i_i2s_cap_tx_pres` | input | `1` | APB clock | level | generated register port | Register i2s_cap: i2s cap tx pres | `rtl/csr/m_vlsit_csr_i2s.sv:98` |
| `o_i2s_ctrl_frm_sel` | output | `1` | APB clock | level | generated register port | Register i2s_ctrl: i2s ctrl frm sel | `rtl/csr/m_vlsit_csr_i2s.sv:101` |
| `o_i2s_ctrl_srst` | output | `1` | APB clock | level | generated register port | Register i2s_ctrl: i2s ctrl srst | `rtl/csr/m_vlsit_csr_i2s.sv:102` |
| `i_hw_clr_i2s_ctrl_srst` | input | `1` | APB clock | pulse | generated register port | Register i2s_ctrl: hw clr i2s ctrl srst | `rtl/csr/m_vlsit_csr_i2s.sv:103` |
| `i_i2s_sts_irq` | input | `1` | APB clock | level | generated register port | Register i2s_sts: i2s sts irq | `rtl/csr/m_vlsit_csr_i2s.sv:106` |
| `i_i2s_sts_rx_busy` | input | `1` | APB clock | level | generated register port | Register i2s_sts: i2s sts rx busy | `rtl/csr/m_vlsit_csr_i2s.sv:107` |
| `i_i2s_sts_tx_busy` | input | `1` | APB clock | level | generated register port | Register i2s_sts: i2s sts tx busy | `rtl/csr/m_vlsit_csr_i2s.sv:108` |
| `o_i2s_irq_raw_frm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_raw: i2s irq raw frm | `rtl/csr/m_vlsit_csr_i2s.sv:111` |
| `i_hw_wdata_i2s_irq_raw_frm` | input | `1` | APB clock | level | generated register port | Register i2s_irq_raw: hw wdata i2s irq raw frm | `rtl/csr/m_vlsit_csr_i2s.sv:112` |
| `i_hw_we_i2s_irq_raw_frm` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw we i2s irq raw frm | `rtl/csr/m_vlsit_csr_i2s.sv:113` |
| `o_i2s_irq_raw_hung` | output | `1` | APB clock | level | generated register port | Register i2s_irq_raw: i2s irq raw hung | `rtl/csr/m_vlsit_csr_i2s.sv:114` |
| `i_hw_wdata_i2s_irq_raw_hung` | input | `1` | APB clock | level | generated register port | Register i2s_irq_raw: hw wdata i2s irq raw hung | `rtl/csr/m_vlsit_csr_i2s.sv:115` |
| `i_hw_we_i2s_irq_raw_hung` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw we i2s irq raw hung | `rtl/csr/m_vlsit_csr_i2s.sv:116` |
| `o_i2s_irq_raw_sync` | output | `1` | APB clock | level | generated register port | Register i2s_irq_raw: i2s irq raw sync | `rtl/csr/m_vlsit_csr_i2s.sv:117` |
| `i_hw_wdata_i2s_irq_raw_sync` | input | `1` | APB clock | level | generated register port | Register i2s_irq_raw: hw wdata i2s irq raw sync | `rtl/csr/m_vlsit_csr_i2s.sv:118` |
| `i_hw_we_i2s_irq_raw_sync` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw we i2s irq raw sync | `rtl/csr/m_vlsit_csr_i2s.sv:119` |
| `o_i2s_irq_raw_rx_ovr` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: i2s irq raw rx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:120` |
| `i_hw_wdata_i2s_irq_raw_rx_ovr` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw wdata i2s irq raw rx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:121` |
| `i_hw_we_i2s_irq_raw_rx_ovr` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw we i2s irq raw rx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:122` |
| `o_i2s_irq_raw_rx_wm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_raw: i2s irq raw rx wm | `rtl/csr/m_vlsit_csr_i2s.sv:123` |
| `i_hw_wdata_i2s_irq_raw_rx_wm` | input | `1` | APB clock | level | generated register port | Register i2s_irq_raw: hw wdata i2s irq raw rx wm | `rtl/csr/m_vlsit_csr_i2s.sv:124` |
| `i_hw_we_i2s_irq_raw_rx_wm` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw we i2s irq raw rx wm | `rtl/csr/m_vlsit_csr_i2s.sv:125` |
| `o_i2s_irq_raw_tx_ovr` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: i2s irq raw tx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:126` |
| `i_hw_wdata_i2s_irq_raw_tx_ovr` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw wdata i2s irq raw tx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:127` |
| `i_hw_we_i2s_irq_raw_tx_ovr` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw we i2s irq raw tx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:128` |
| `o_i2s_irq_raw_tx_und` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: i2s irq raw tx und | `rtl/csr/m_vlsit_csr_i2s.sv:129` |
| `i_hw_wdata_i2s_irq_raw_tx_und` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw wdata i2s irq raw tx und | `rtl/csr/m_vlsit_csr_i2s.sv:130` |
| `i_hw_we_i2s_irq_raw_tx_und` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw we i2s irq raw tx und | `rtl/csr/m_vlsit_csr_i2s.sv:131` |
| `o_i2s_irq_raw_tx_wm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_raw: i2s irq raw tx wm | `rtl/csr/m_vlsit_csr_i2s.sv:132` |
| `i_hw_wdata_i2s_irq_raw_tx_wm` | input | `1` | APB clock | level | generated register port | Register i2s_irq_raw: hw wdata i2s irq raw tx wm | `rtl/csr/m_vlsit_csr_i2s.sv:133` |
| `i_hw_we_i2s_irq_raw_tx_wm` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_raw: hw we i2s irq raw tx wm | `rtl/csr/m_vlsit_csr_i2s.sv:134` |
| `o_i2s_irq_en_frm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_en: i2s irq en frm | `rtl/csr/m_vlsit_csr_i2s.sv:137` |
| `o_i2s_irq_en_hung` | output | `1` | APB clock | level | generated register port | Register i2s_irq_en: i2s irq en hung | `rtl/csr/m_vlsit_csr_i2s.sv:138` |
| `o_i2s_irq_en_sync` | output | `1` | APB clock | level | generated register port | Register i2s_irq_en: i2s irq en sync | `rtl/csr/m_vlsit_csr_i2s.sv:139` |
| `o_i2s_irq_en_rx_ovr` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_en: i2s irq en rx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:140` |
| `o_i2s_irq_en_rx_wm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_en: i2s irq en rx wm | `rtl/csr/m_vlsit_csr_i2s.sv:141` |
| `o_i2s_irq_en_tx_ovr` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_en: i2s irq en tx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:142` |
| `o_i2s_irq_en_tx_und` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_en: i2s irq en tx und | `rtl/csr/m_vlsit_csr_i2s.sv:143` |
| `o_i2s_irq_en_tx_wm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_en: i2s irq en tx wm | `rtl/csr/m_vlsit_csr_i2s.sv:144` |
| `o_i2s_irq_inj_frm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_inj: i2s irq inj frm | `rtl/csr/m_vlsit_csr_i2s.sv:147` |
| `o_i2s_irq_inj_hung` | output | `1` | APB clock | level | generated register port | Register i2s_irq_inj: i2s irq inj hung | `rtl/csr/m_vlsit_csr_i2s.sv:148` |
| `o_i2s_irq_inj_sync` | output | `1` | APB clock | level | generated register port | Register i2s_irq_inj: i2s irq inj sync | `rtl/csr/m_vlsit_csr_i2s.sv:149` |
| `o_i2s_irq_inj_rx_ovr` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_inj: i2s irq inj rx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:150` |
| `o_i2s_irq_inj_rx_wm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_inj: i2s irq inj rx wm | `rtl/csr/m_vlsit_csr_i2s.sv:151` |
| `o_i2s_irq_inj_tx_ovr` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_inj: i2s irq inj tx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:152` |
| `o_i2s_irq_inj_tx_und` | output | `1` | APB clock | pulse | generated register port | Register i2s_irq_inj: i2s irq inj tx und | `rtl/csr/m_vlsit_csr_i2s.sv:153` |
| `o_i2s_irq_inj_tx_wm` | output | `1` | APB clock | level | generated register port | Register i2s_irq_inj: i2s irq inj tx wm | `rtl/csr/m_vlsit_csr_i2s.sv:154` |
| `i_i2s_irq_sts_frm` | input | `1` | APB clock | level | generated register port | Register i2s_irq_sts: i2s irq sts frm | `rtl/csr/m_vlsit_csr_i2s.sv:157` |
| `i_i2s_irq_sts_hung` | input | `1` | APB clock | level | generated register port | Register i2s_irq_sts: i2s irq sts hung | `rtl/csr/m_vlsit_csr_i2s.sv:158` |
| `i_i2s_irq_sts_sync` | input | `1` | APB clock | level | generated register port | Register i2s_irq_sts: i2s irq sts sync | `rtl/csr/m_vlsit_csr_i2s.sv:159` |
| `i_i2s_irq_sts_rx_ovr` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_sts: i2s irq sts rx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:160` |
| `i_i2s_irq_sts_rx_wm` | input | `1` | APB clock | level | generated register port | Register i2s_irq_sts: i2s irq sts rx wm | `rtl/csr/m_vlsit_csr_i2s.sv:161` |
| `i_i2s_irq_sts_tx_ovr` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_sts: i2s irq sts tx ovr | `rtl/csr/m_vlsit_csr_i2s.sv:162` |
| `i_i2s_irq_sts_tx_und` | input | `1` | APB clock | pulse | generated register port | Register i2s_irq_sts: i2s irq sts tx und | `rtl/csr/m_vlsit_csr_i2s.sv:163` |
| `i_i2s_irq_sts_tx_wm` | input | `1` | APB clock | level | generated register port | Register i2s_irq_sts: i2s irq sts tx wm | `rtl/csr/m_vlsit_csr_i2s.sv:164` |
| `o_i2s_tx_ctrl_dma` | output | `1` | APB clock | level | generated register port | Register i2s_tx_ctrl: i2s tx ctrl dma | `rtl/csr/m_vlsit_csr_i2s.sv:167` |
| `o_i2s_tx_ctrl_tri` | output | `1` | APB clock | level | generated register port | Register i2s_tx_ctrl: i2s tx ctrl tri | `rtl/csr/m_vlsit_csr_i2s.sv:168` |
| `o_i2s_tx_ctrl_auto` | output | `1` | APB clock | level | generated register port | Register i2s_tx_ctrl: i2s tx ctrl auto | `rtl/csr/m_vlsit_csr_i2s.sv:169` |
| `o_i2s_tx_ctrl_ondem` | output | `1` | APB clock | level | generated register port | Register i2s_tx_ctrl: i2s tx ctrl ondem | `rtl/csr/m_vlsit_csr_i2s.sv:170` |
| `o_i2s_tx_ctrl_shr` | output | `1` | APB clock | level | generated register port | Register i2s_tx_ctrl: i2s tx ctrl shr | `rtl/csr/m_vlsit_csr_i2s.sv:171` |
| `o_i2s_tx_ctrl_role` | output | `1` | APB clock | level | generated register port | Register i2s_tx_ctrl: i2s tx ctrl role | `rtl/csr/m_vlsit_csr_i2s.sv:172` |
| `o_i2s_tx_ctrl_flush` | output | `1` | APB clock | pulse | generated register port | Register i2s_tx_ctrl: i2s tx ctrl flush | `rtl/csr/m_vlsit_csr_i2s.sv:173` |
| `i_hw_clr_i2s_tx_ctrl_flush` | input | `1` | APB clock | pulse | generated register port | Register i2s_tx_ctrl: hw clr i2s tx ctrl flush | `rtl/csr/m_vlsit_csr_i2s.sv:174` |
| `o_i2s_tx_ctrl_srst` | output | `1` | APB clock | level | generated register port | Register i2s_tx_ctrl: i2s tx ctrl srst | `rtl/csr/m_vlsit_csr_i2s.sv:175` |
| `i_hw_clr_i2s_tx_ctrl_srst` | input | `1` | APB clock | pulse | generated register port | Register i2s_tx_ctrl: hw clr i2s tx ctrl srst | `rtl/csr/m_vlsit_csr_i2s.sv:176` |
| `o_i2s_tx_ctrl_en` | output | `1` | APB clock | level | generated register port | Register i2s_tx_ctrl: i2s tx ctrl en | `rtl/csr/m_vlsit_csr_i2s.sv:177` |
| `o_i2s_tx_frame_data_w` | output | `[5:0]` | APB clock | bus | generated register port | Register i2s_tx_frame: i2s tx frame data w | `rtl/csr/m_vlsit_csr_i2s.sv:180` |
| `o_i2s_tx_frame_slot_w` | output | `[5:0]` | APB clock | bus | generated register port | Register i2s_tx_frame: i2s tx frame slot w | `rtl/csr/m_vlsit_csr_i2s.sv:181` |
| `o_i2s_tx_frame_nslot` | output | `[5:0]` | APB clock | bus | generated register port | Register i2s_tx_frame: i2s tx frame nslot | `rtl/csr/m_vlsit_csr_i2s.sv:182` |
| `o_i2s_tx_frame_pack` | output | `1` | APB clock | level | generated register port | Register i2s_tx_frame: i2s tx frame pack | `rtl/csr/m_vlsit_csr_i2s.sv:183` |
| `o_i2s_tx_frame_align` | output | `1` | APB clock | level | generated register port | Register i2s_tx_frame: i2s tx frame align | `rtl/csr/m_vlsit_csr_i2s.sv:184` |
| `o_i2s_tx_frame_fmt` | output | `[2:0]` | APB clock | bus | generated register port | Register i2s_tx_frame: i2s tx frame fmt | `rtl/csr/m_vlsit_csr_i2s.sv:185` |
| `o_i2s_tx_sync_bpol` | output | `1` | APB clock | level | generated register port | Register i2s_tx_sync: i2s tx sync bpol | `rtl/csr/m_vlsit_csr_i2s.sv:188` |
| `o_i2s_tx_sync_fse` | output | `1` | APB clock | level | generated register port | Register i2s_tx_sync: i2s tx sync fse | `rtl/csr/m_vlsit_csr_i2s.sv:189` |
| `o_i2s_tx_sync_fsp` | output | `1` | APB clock | level | generated register port | Register i2s_tx_sync: i2s tx sync fsp | `rtl/csr/m_vlsit_csr_i2s.sv:190` |
| `o_i2s_tx_sync_sync_w` | output | `[5:0]` | APB clock | bus | generated register port | Register i2s_tx_sync: i2s tx sync sync w | `rtl/csr/m_vlsit_csr_i2s.sv:191` |
| `o_i2s_tx_clk_div` | output | `[15:0]` | APB clock | bus | generated register port | Register i2s_tx_clk: i2s tx clk div | `rtl/csr/m_vlsit_csr_i2s.sv:194` |
| `o_i2s_tx_mask_mask` | output | `[31:0]` | APB clock | bus | generated register port | Register i2s_tx_mask: i2s tx mask mask | `rtl/csr/m_vlsit_csr_i2s.sv:197` |
| `o_i2s_tx_fifo_wm` | output | `[11:0]` | APB clock | bus | generated register port | Register i2s_tx_fifo: i2s tx fifo wm | `rtl/csr/m_vlsit_csr_i2s.sv:200` |
| `i_i2s_tx_sts_level` | input | `[11:0]` | APB clock | bus | generated register port | Register i2s_tx_sts: i2s tx sts level | `rtl/csr/m_vlsit_csr_i2s.sv:203` |
| `o_i2s_tx_sts_hung` | output | `1` | APB clock | level | generated register port | Register i2s_tx_sts: i2s tx sts hung | `rtl/csr/m_vlsit_csr_i2s.sv:204` |
| `i_hw_wdata_i2s_tx_sts_hung` | input | `1` | APB clock | level | generated register port | Register i2s_tx_sts: hw wdata i2s tx sts hung | `rtl/csr/m_vlsit_csr_i2s.sv:205` |
| `i_hw_we_i2s_tx_sts_hung` | input | `1` | APB clock | pulse | generated register port | Register i2s_tx_sts: hw we i2s tx sts hung | `rtl/csr/m_vlsit_csr_i2s.sv:206` |
| `o_i2s_tx_sts_sync` | output | `1` | APB clock | level | generated register port | Register i2s_tx_sts: i2s tx sts sync | `rtl/csr/m_vlsit_csr_i2s.sv:207` |
| `i_hw_wdata_i2s_tx_sts_sync` | input | `1` | APB clock | level | generated register port | Register i2s_tx_sts: hw wdata i2s tx sts sync | `rtl/csr/m_vlsit_csr_i2s.sv:208` |
| `i_hw_we_i2s_tx_sts_sync` | input | `1` | APB clock | pulse | generated register port | Register i2s_tx_sts: hw we i2s tx sts sync | `rtl/csr/m_vlsit_csr_i2s.sv:209` |
| `i_i2s_tx_sts_full` | input | `1` | APB clock | level | generated register port | Register i2s_tx_sts: i2s tx sts full | `rtl/csr/m_vlsit_csr_i2s.sv:210` |
| `i_i2s_tx_sts_empty` | input | `1` | APB clock | level | generated register port | Register i2s_tx_sts: i2s tx sts empty | `rtl/csr/m_vlsit_csr_i2s.sv:211` |
| `i_i2s_tx_sts_busy` | input | `1` | APB clock | level | generated register port | Register i2s_tx_sts: i2s tx sts busy | `rtl/csr/m_vlsit_csr_i2s.sv:212` |
| `o_i2s_tx_data_data` | output | `[31:0]` | APB clock | bus | generated register port | Register i2s_tx_data: i2s tx data data | `rtl/csr/m_vlsit_csr_i2s.sv:215` |
| `i_hw_clr_i2s_tx_data_data` | input | `1` | APB clock | pulse | generated register port | Register i2s_tx_data: hw clr i2s tx data data | `rtl/csr/m_vlsit_csr_i2s.sv:216` |
| `o_i2s_tx_tmo_tmo` | output | `[15:0]` | APB clock | bus | generated register port | Register i2s_tx_tmo: i2s tx tmo tmo | `rtl/csr/m_vlsit_csr_i2s.sv:219` |
| `o_i2s_rx_ctrl_dma` | output | `1` | APB clock | level | generated register port | Register i2s_rx_ctrl: i2s rx ctrl dma | `rtl/csr/m_vlsit_csr_i2s.sv:222` |
| `o_i2s_rx_ctrl_tri` | output | `1` | APB clock | level | generated register port | Register i2s_rx_ctrl: i2s rx ctrl tri | `rtl/csr/m_vlsit_csr_i2s.sv:223` |
| `o_i2s_rx_ctrl_auto` | output | `1` | APB clock | level | generated register port | Register i2s_rx_ctrl: i2s rx ctrl auto | `rtl/csr/m_vlsit_csr_i2s.sv:224` |
| `o_i2s_rx_ctrl_ondem` | output | `1` | APB clock | level | generated register port | Register i2s_rx_ctrl: i2s rx ctrl ondem | `rtl/csr/m_vlsit_csr_i2s.sv:225` |
| `o_i2s_rx_ctrl_shr` | output | `1` | APB clock | level | generated register port | Register i2s_rx_ctrl: i2s rx ctrl shr | `rtl/csr/m_vlsit_csr_i2s.sv:226` |
| `o_i2s_rx_ctrl_role` | output | `1` | APB clock | level | generated register port | Register i2s_rx_ctrl: i2s rx ctrl role | `rtl/csr/m_vlsit_csr_i2s.sv:227` |
| `o_i2s_rx_ctrl_flush` | output | `1` | APB clock | pulse | generated register port | Register i2s_rx_ctrl: i2s rx ctrl flush | `rtl/csr/m_vlsit_csr_i2s.sv:228` |
| `i_hw_clr_i2s_rx_ctrl_flush` | input | `1` | APB clock | pulse | generated register port | Register i2s_rx_ctrl: hw clr i2s rx ctrl flush | `rtl/csr/m_vlsit_csr_i2s.sv:229` |
| `o_i2s_rx_ctrl_srst` | output | `1` | APB clock | level | generated register port | Register i2s_rx_ctrl: i2s rx ctrl srst | `rtl/csr/m_vlsit_csr_i2s.sv:230` |
| `i_hw_clr_i2s_rx_ctrl_srst` | input | `1` | APB clock | pulse | generated register port | Register i2s_rx_ctrl: hw clr i2s rx ctrl srst | `rtl/csr/m_vlsit_csr_i2s.sv:231` |
| `o_i2s_rx_ctrl_en` | output | `1` | APB clock | level | generated register port | Register i2s_rx_ctrl: i2s rx ctrl en | `rtl/csr/m_vlsit_csr_i2s.sv:232` |
| `o_i2s_rx_frame_data_w` | output | `[5:0]` | APB clock | bus | generated register port | Register i2s_rx_frame: i2s rx frame data w | `rtl/csr/m_vlsit_csr_i2s.sv:235` |
| `o_i2s_rx_frame_slot_w` | output | `[5:0]` | APB clock | bus | generated register port | Register i2s_rx_frame: i2s rx frame slot w | `rtl/csr/m_vlsit_csr_i2s.sv:236` |
| `o_i2s_rx_frame_nslot` | output | `[5:0]` | APB clock | bus | generated register port | Register i2s_rx_frame: i2s rx frame nslot | `rtl/csr/m_vlsit_csr_i2s.sv:237` |
| `o_i2s_rx_frame_pack` | output | `1` | APB clock | level | generated register port | Register i2s_rx_frame: i2s rx frame pack | `rtl/csr/m_vlsit_csr_i2s.sv:238` |
| `o_i2s_rx_frame_align` | output | `1` | APB clock | level | generated register port | Register i2s_rx_frame: i2s rx frame align | `rtl/csr/m_vlsit_csr_i2s.sv:239` |
| `o_i2s_rx_frame_fmt` | output | `[2:0]` | APB clock | bus | generated register port | Register i2s_rx_frame: i2s rx frame fmt | `rtl/csr/m_vlsit_csr_i2s.sv:240` |
| `o_i2s_rx_sync_bpol` | output | `1` | APB clock | level | generated register port | Register i2s_rx_sync: i2s rx sync bpol | `rtl/csr/m_vlsit_csr_i2s.sv:243` |
| `o_i2s_rx_sync_fse` | output | `1` | APB clock | level | generated register port | Register i2s_rx_sync: i2s rx sync fse | `rtl/csr/m_vlsit_csr_i2s.sv:244` |
| `o_i2s_rx_sync_fsp` | output | `1` | APB clock | level | generated register port | Register i2s_rx_sync: i2s rx sync fsp | `rtl/csr/m_vlsit_csr_i2s.sv:245` |
| `o_i2s_rx_sync_sync_w` | output | `[5:0]` | APB clock | bus | generated register port | Register i2s_rx_sync: i2s rx sync sync w | `rtl/csr/m_vlsit_csr_i2s.sv:246` |
| `o_i2s_rx_clk_div` | output | `[15:0]` | APB clock | bus | generated register port | Register i2s_rx_clk: i2s rx clk div | `rtl/csr/m_vlsit_csr_i2s.sv:249` |
| `o_i2s_rx_mask_mask` | output | `[31:0]` | APB clock | bus | generated register port | Register i2s_rx_mask: i2s rx mask mask | `rtl/csr/m_vlsit_csr_i2s.sv:252` |
| `o_i2s_rx_fifo_wm` | output | `[11:0]` | APB clock | bus | generated register port | Register i2s_rx_fifo: i2s rx fifo wm | `rtl/csr/m_vlsit_csr_i2s.sv:255` |
| `i_i2s_rx_sts_level` | input | `[11:0]` | APB clock | bus | generated register port | Register i2s_rx_sts: i2s rx sts level | `rtl/csr/m_vlsit_csr_i2s.sv:258` |
| `o_i2s_rx_sts_hung` | output | `1` | APB clock | level | generated register port | Register i2s_rx_sts: i2s rx sts hung | `rtl/csr/m_vlsit_csr_i2s.sv:259` |
| `i_hw_wdata_i2s_rx_sts_hung` | input | `1` | APB clock | level | generated register port | Register i2s_rx_sts: hw wdata i2s rx sts hung | `rtl/csr/m_vlsit_csr_i2s.sv:260` |
| `i_hw_we_i2s_rx_sts_hung` | input | `1` | APB clock | pulse | generated register port | Register i2s_rx_sts: hw we i2s rx sts hung | `rtl/csr/m_vlsit_csr_i2s.sv:261` |
| `o_i2s_rx_sts_sync` | output | `1` | APB clock | level | generated register port | Register i2s_rx_sts: i2s rx sts sync | `rtl/csr/m_vlsit_csr_i2s.sv:262` |
| `i_hw_wdata_i2s_rx_sts_sync` | input | `1` | APB clock | level | generated register port | Register i2s_rx_sts: hw wdata i2s rx sts sync | `rtl/csr/m_vlsit_csr_i2s.sv:263` |
| `i_hw_we_i2s_rx_sts_sync` | input | `1` | APB clock | pulse | generated register port | Register i2s_rx_sts: hw we i2s rx sts sync | `rtl/csr/m_vlsit_csr_i2s.sv:264` |
| `i_i2s_rx_sts_full` | input | `1` | APB clock | level | generated register port | Register i2s_rx_sts: i2s rx sts full | `rtl/csr/m_vlsit_csr_i2s.sv:265` |
| `i_i2s_rx_sts_empty` | input | `1` | APB clock | level | generated register port | Register i2s_rx_sts: i2s rx sts empty | `rtl/csr/m_vlsit_csr_i2s.sv:266` |
| `i_i2s_rx_sts_busy` | input | `1` | APB clock | level | generated register port | Register i2s_rx_sts: i2s rx sts busy | `rtl/csr/m_vlsit_csr_i2s.sv:267` |
| `i_i2s_rx_data_data` | input | `[31:0]` | APB clock | bus | generated register port | Register i2s_rx_data: i2s rx data data | `rtl/csr/m_vlsit_csr_i2s.sv:270` |
| `o_i2s_rx_tmo_tmo` | output | `[15:0]` | APB clock | bus | generated register port | Register i2s_rx_tmo: i2s rx tmo tmo | `rtl/csr/m_vlsit_csr_i2s.sv:273` |

Parameters: `PARA_ASYNCHRONOUS` = 32'd0: select same-clock or asynchronous bus-to-register crossing logic.

### 5.12 `m_vlsit_csr_sync`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_clk_dst` | input | `1` | destination clock | clock | custom | Destination clock and reset: clk dst | `rtl/csr/m_vlsit_csr_sync.sv:24` |
| `i_rst_n_dst` | input | `1` | asynchronous assertion | reset | custom | Destination clock and reset: rst n dst | `rtl/csr/m_vlsit_csr_sync.sv:25` |
| `i_d` | input | `1` | destination clock | level | custom | Synchronized bit: d | `rtl/csr/m_vlsit_csr_sync.sv:28` |
| `o_q` | output | `1` | destination clock | level | custom | Synchronized bit: q | `rtl/csr/m_vlsit_csr_sync.sv:29` |

Parameters: `PARA_LEVELS` = 2: number of synchronizer stages that the generated CSR module asks for.

## 6. CSR map

Source: `spec/I2S_CSR.json` and `spec/I2S_CSR.xlsx`; the offsets were matched to the constants of `rtl/csr/m_vlsit_csr_i2s.sv`. Software-visible register workbook for this task: written after approval, see section 8.7.

| Offset | Register | Field | Bits | Access | Reset | Function | Evidence |
|---|---|---|---|---|---|---|---|
| 0x0 | `i2s_version` | `major` | [31:16] | ro | 0x1 | Major version number. A change marks an incompatible register or behavior change. | `rtl/csr/m_vlsit_csr_i2s.sv:24` |
| 0x0 | `i2s_version` | `minor` | [15:0] | ro | 0x0 | Minor version number. A change marks a compatible addition. | `rtl/csr/m_vlsit_csr_i2s.sv:24` |
| 0x4 | `i2s_cap` | `tx_pres` | [0] | ro | 0x1 | Transmitter present. Tells whether the transmit unit exists in this build. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `rx_pres` | [1] | ro | 0x1 | Receiver present. Tells whether the receive unit exists in this build. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `tx_lines` | [6:4] | ro | 0x1 | Number of transmit data lines. Each line carries the whole frame in parallel. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `rx_lines` | [10:8] | ro | 0x1 | Number of receive data lines. Each line carries the whole frame in parallel. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `depth_l2` | [15:12] | ro | 0x4 | FIFO depth as a power of two. The depth of the FIFO of every data line is two to this power. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `max_slot` | [21:16] | ro | 0x20 | Largest frame length. The number of slots per frame cannot exceed this value. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `pack` | [24] | ro | 0x1 | Packing present. Tells whether two 16-bit samples can share one FIFO word. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `div` | [25] | ro | 0x1 | Bit clock divider present. Tells whether the unit can act as master with an internal bit clock. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `ondem` | [26] | ro | 0x1 | On-demand frame start present. Tells whether a master can wait for FIFO data or space before starting a frame. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `tri` | [27] | ro | 0x1 | Slot tri-state present. Tells whether masked transmit slots can release the data lines. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `hung` | [28] | ro | 0x1 | Timeout detector present. Tells whether the hung-clock timer exists. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `dma` | [29] | ro | 0x1 | DMA handshake present. Tells whether the request and acknowledge pins exist. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x4 | `i2s_cap` | `fmt_ext` | [30] | ro | 0x1 | Extended formats present. Tells whether formats other than the Philips frame and slot counts above 2 are built. | `rtl/csr/m_vlsit_csr_i2s.sv:25` |
| 0x8 | `i2s_ctrl` | `srst` | [0] | wo | 0x0 | Global soft reset. Writing 1 resets both units, their FIFOs and their status; the configuration registers keep their values and the bit clears itself. | `rtl/csr/m_vlsit_csr_i2s.sv:26` |
| 0x8 | `i2s_ctrl` | `frm_sel` | [4] | rw | 0x0 | Frame-done source. Chooses which unit raises the frame-done interrupt at the end of each frame. | `rtl/csr/m_vlsit_csr_i2s.sv:26` |
| 0xC | `i2s_sts` | `tx_busy` | [0] | ro | 0x0 | Transmitter busy. High from the enable of the transmitter until it has finished its last frame after a disable. | `rtl/csr/m_vlsit_csr_i2s.sv:27` |
| 0xC | `i2s_sts` | `rx_busy` | [1] | ro | 0x0 | Receiver busy. High from the enable of the receiver until it has finished its last frame after a disable. | `rtl/csr/m_vlsit_csr_i2s.sv:27` |
| 0xC | `i2s_sts` | `irq` | [4] | ro | 0x0 | Interrupt pending. High while at least one unmasked interrupt cause is set. | `rtl/csr/m_vlsit_csr_i2s.sv:27` |
| 0x10 | `i2s_irq_raw` | `tx_wm` | [0] | w1c | 0x0 | Transmit FIFO at or below its watermark. Level cause: it stays set while the condition holds. Set by hardware. | `rtl/csr/m_vlsit_csr_i2s.sv:28` |
| 0x10 | `i2s_irq_raw` | `tx_und` | [1] | w1c | 0x0 | Transmit underrun. A slot needed a word and the transmit FIFO was empty; the slot sent zeros. Set by hardware. | `rtl/csr/m_vlsit_csr_i2s.sv:28` |
| 0x10 | `i2s_irq_raw` | `tx_ovr` | [2] | w1c | 0x0 | Transmit overrun. A write to the transmit data register found the FIFO full and was dropped. Set by hardware. | `rtl/csr/m_vlsit_csr_i2s.sv:28` |
| 0x10 | `i2s_irq_raw` | `rx_wm` | [3] | w1c | 0x0 | Receive FIFO at or above its watermark. Level cause: it stays set while the condition holds. Set by hardware. | `rtl/csr/m_vlsit_csr_i2s.sv:28` |
| 0x10 | `i2s_irq_raw` | `rx_ovr` | [4] | w1c | 0x0 | Receive overrun. A received word found the receive FIFO full and was dropped. Set by hardware. | `rtl/csr/m_vlsit_csr_i2s.sv:28` |
| 0x10 | `i2s_irq_raw` | `sync` | [5] | w1c | 0x0 | Frame sync error. An external frame sync arrived while the unit was still running the previous frame. Set by hardware. | `rtl/csr/m_vlsit_csr_i2s.sv:28` |
| 0x10 | `i2s_irq_raw` | `hung` | [6] | w1c | 0x0 | Hung clock. No bit clock or frame sync arrived within the programmed timeout. Set by hardware. | `rtl/csr/m_vlsit_csr_i2s.sv:28` |
| 0x10 | `i2s_irq_raw` | `frm` | [7] | w1c | 0x0 | Frame done. One frame of the unit selected by i2s_ctrl.frm_sel has completed. Set by hardware. | `rtl/csr/m_vlsit_csr_i2s.sv:28` |
| 0x14 | `i2s_irq_en` | `tx_wm` | [0] | rw | 0x0 | Enable of the cause: Transmit FIFO at or below its watermark. Level cause: it stays set while the condition holds. | `rtl/csr/m_vlsit_csr_i2s.sv:29` |
| 0x14 | `i2s_irq_en` | `tx_und` | [1] | rw | 0x0 | Enable of the cause: Transmit underrun. A slot needed a word and the transmit FIFO was empty; the slot sent zeros. | `rtl/csr/m_vlsit_csr_i2s.sv:29` |
| 0x14 | `i2s_irq_en` | `tx_ovr` | [2] | rw | 0x0 | Enable of the cause: Transmit overrun. A write to the transmit data register found the FIFO full and was dropped. | `rtl/csr/m_vlsit_csr_i2s.sv:29` |
| 0x14 | `i2s_irq_en` | `rx_wm` | [3] | rw | 0x0 | Enable of the cause: Receive FIFO at or above its watermark. Level cause: it stays set while the condition holds. | `rtl/csr/m_vlsit_csr_i2s.sv:29` |
| 0x14 | `i2s_irq_en` | `rx_ovr` | [4] | rw | 0x0 | Enable of the cause: Receive overrun. A received word found the receive FIFO full and was dropped. | `rtl/csr/m_vlsit_csr_i2s.sv:29` |
| 0x14 | `i2s_irq_en` | `sync` | [5] | rw | 0x0 | Enable of the cause: Frame sync error. An external frame sync arrived while the unit was still running the previous frame. | `rtl/csr/m_vlsit_csr_i2s.sv:29` |
| 0x14 | `i2s_irq_en` | `hung` | [6] | rw | 0x0 | Enable of the cause: Hung clock. No bit clock or frame sync arrived within the programmed timeout. | `rtl/csr/m_vlsit_csr_i2s.sv:29` |
| 0x14 | `i2s_irq_en` | `frm` | [7] | rw | 0x0 | Enable of the cause: Frame done. One frame of the unit selected by i2s_ctrl.frm_sel has completed. | `rtl/csr/m_vlsit_csr_i2s.sv:29` |
| 0x18 | `i2s_irq_inj` | `tx_wm` | [0] | rw | 0x0 | Injection of the cause: Transmit FIFO at or below its watermark. Level cause: it stays set while the condition holds. | `rtl/csr/m_vlsit_csr_i2s.sv:30` |
| 0x18 | `i2s_irq_inj` | `tx_und` | [1] | rw | 0x0 | Injection of the cause: Transmit underrun. A slot needed a word and the transmit FIFO was empty; the slot sent zeros. | `rtl/csr/m_vlsit_csr_i2s.sv:30` |
| 0x18 | `i2s_irq_inj` | `tx_ovr` | [2] | rw | 0x0 | Injection of the cause: Transmit overrun. A write to the transmit data register found the FIFO full and was dropped. | `rtl/csr/m_vlsit_csr_i2s.sv:30` |
| 0x18 | `i2s_irq_inj` | `rx_wm` | [3] | rw | 0x0 | Injection of the cause: Receive FIFO at or above its watermark. Level cause: it stays set while the condition holds. | `rtl/csr/m_vlsit_csr_i2s.sv:30` |
| 0x18 | `i2s_irq_inj` | `rx_ovr` | [4] | rw | 0x0 | Injection of the cause: Receive overrun. A received word found the receive FIFO full and was dropped. | `rtl/csr/m_vlsit_csr_i2s.sv:30` |
| 0x18 | `i2s_irq_inj` | `sync` | [5] | rw | 0x0 | Injection of the cause: Frame sync error. An external frame sync arrived while the unit was still running the previous frame. | `rtl/csr/m_vlsit_csr_i2s.sv:30` |
| 0x18 | `i2s_irq_inj` | `hung` | [6] | rw | 0x0 | Injection of the cause: Hung clock. No bit clock or frame sync arrived within the programmed timeout. | `rtl/csr/m_vlsit_csr_i2s.sv:30` |
| 0x18 | `i2s_irq_inj` | `frm` | [7] | rw | 0x0 | Injection of the cause: Frame done. One frame of the unit selected by i2s_ctrl.frm_sel has completed. | `rtl/csr/m_vlsit_csr_i2s.sv:30` |
| 0x1C | `i2s_irq_sts` | `tx_wm` | [0] | ro | 0x0 | Masked status of the cause: Transmit FIFO at or below its watermark. Level cause: it stays set while the condition holds. | `rtl/csr/m_vlsit_csr_i2s.sv:31` |
| 0x1C | `i2s_irq_sts` | `tx_und` | [1] | ro | 0x0 | Masked status of the cause: Transmit underrun. A slot needed a word and the transmit FIFO was empty; the slot sent zeros. | `rtl/csr/m_vlsit_csr_i2s.sv:31` |
| 0x1C | `i2s_irq_sts` | `tx_ovr` | [2] | ro | 0x0 | Masked status of the cause: Transmit overrun. A write to the transmit data register found the FIFO full and was dropped. | `rtl/csr/m_vlsit_csr_i2s.sv:31` |
| 0x1C | `i2s_irq_sts` | `rx_wm` | [3] | ro | 0x0 | Masked status of the cause: Receive FIFO at or above its watermark. Level cause: it stays set while the condition holds. | `rtl/csr/m_vlsit_csr_i2s.sv:31` |
| 0x1C | `i2s_irq_sts` | `rx_ovr` | [4] | ro | 0x0 | Masked status of the cause: Receive overrun. A received word found the receive FIFO full and was dropped. | `rtl/csr/m_vlsit_csr_i2s.sv:31` |
| 0x1C | `i2s_irq_sts` | `sync` | [5] | ro | 0x0 | Masked status of the cause: Frame sync error. An external frame sync arrived while the unit was still running the previous frame. | `rtl/csr/m_vlsit_csr_i2s.sv:31` |
| 0x1C | `i2s_irq_sts` | `hung` | [6] | ro | 0x0 | Masked status of the cause: Hung clock. No bit clock or frame sync arrived within the programmed timeout. | `rtl/csr/m_vlsit_csr_i2s.sv:31` |
| 0x1C | `i2s_irq_sts` | `frm` | [7] | ro | 0x0 | Masked status of the cause: Frame done. One frame of the unit selected by i2s_ctrl.frm_sel has completed. | `rtl/csr/m_vlsit_csr_i2s.sv:31` |
| 0x100 | `i2s_tx_ctrl` | `en` | [0] | rw | 0x0 | Transmit enable. Starts the unit with the configuration latched at the rising edge of this bit; clearing it stops the unit at the end of the running frame. | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x100 | `i2s_tx_ctrl` | `srst` | [1] | wo | 0x0 | Transmit soft reset. Writing 1 resets the unit, its FIFO and its status; the configuration keeps its values and the bit clears itself. | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x100 | `i2s_tx_ctrl` | `flush` | [2] | wo | 0x0 | Transmit FIFO flush. Writing 1 empties the FIFO of the unit and clears its error latch; the bit clears itself. | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x100 | `i2s_tx_ctrl` | `role` | [4] | rw | 0x0 | Transmit role. Master generates the bit clock and frame sync from the master clock; slave follows the external ones. | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x100 | `i2s_tx_ctrl` | `shr` | [5] | rw | 0x0 | Share clock. The unit uses the bit clock and frame sync of the other unit instead of its own. | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x100 | `i2s_tx_ctrl` | `ondem` | [6] | rw | 0x0 | On-demand frame start. A master starts a frame only when the FIFO holds a whole frame of data (transmit) or has room for it (receive). | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x100 | `i2s_tx_ctrl` | `auto` | [7] | rw | 0x0 | Auto restart. After an underrun or overrun the unit resumes by itself at the start of the first frame for which the FIFO is ready; otherwise it stays in the err | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x100 | `i2s_tx_ctrl` | `tri` | [8] | rw | 0x0 | Release masked slots. Masked slots release the data lines (high impedance) instead of driving zeros; used on shared TDM lines. | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x100 | `i2s_tx_ctrl` | `dma` | [9] | rw | 0x0 | DMA request enable. Connects the watermark condition of the FIFO to the DMA request output. | `rtl/csr/m_vlsit_csr_i2s.sv:32` |
| 0x104 | `i2s_tx_frame` | `fmt` | [2:0] | rw | 0x1 | Frame format. Selects one of the ready-made frame formats; custom uses the sync register. | `rtl/csr/m_vlsit_csr_i2s.sv:33` |
| 0x104 | `i2s_tx_frame` | `align` | [3] | rw | 0x0 | Sample alignment in the FIFO word. Chooses whether a sample sits in the low or the high bits of the 32-bit word. | `rtl/csr/m_vlsit_csr_i2s.sv:33` |
| 0x104 | `i2s_tx_frame` | `pack` | [4] | rw | 0x0 | Packing. Puts two 16-bit samples in one FIFO word, first sample in the low half. | `rtl/csr/m_vlsit_csr_i2s.sv:33` |
| 0x104 | `i2s_tx_frame` | `nslot` | [13:8] | rw | 0x2 | Slots per frame. Number of time slots in one frame; a stereo I2S frame has 2. | `rtl/csr/m_vlsit_csr_i2s.sv:33` |
| 0x104 | `i2s_tx_frame` | `slot_w` | [21:16] | rw | 0x20 | Slot width. Number of bit clocks of one slot. | `rtl/csr/m_vlsit_csr_i2s.sv:33` |
| 0x104 | `i2s_tx_frame` | `data_w` | [29:24] | rw | 0x20 | Data width. Number of valid sample bits at the start of a slot, most significant bit first; the rest of the slot is zero (transmit) or ignored (receive). | `rtl/csr/m_vlsit_csr_i2s.sv:33` |
| 0x108 | `i2s_tx_sync` | `sync_w` | [5:0] | rw | 0x1 | Frame sync width. Number of bit clocks the frame sync is active at the start of a frame. | `rtl/csr/m_vlsit_csr_i2s.sv:34` |
| 0x108 | `i2s_tx_sync` | `fsp` | [8] | rw | 0x0 | Frame sync polarity. Selects the active level of the frame sync. | `rtl/csr/m_vlsit_csr_i2s.sv:34` |
| 0x108 | `i2s_tx_sync` | `fse` | [9] | rw | 0x1 | Frame sync early. Chooses whether the frame sync starts one bit clock before the first bit or together with it. | `rtl/csr/m_vlsit_csr_i2s.sv:34` |
| 0x108 | `i2s_tx_sync` | `bpol` | [12] | rw | 0x0 | Bit clock polarity. Selects the clock edge that launches data and the edge that samples it. | `rtl/csr/m_vlsit_csr_i2s.sv:34` |
| 0x10C | `i2s_tx_clk` | `div` | [15:0] | rw | 0x2 | Bit clock divider. Number of master clock cycles in each half period of the bit clock, so the bit clock is the master clock divided by twice this value. | `rtl/csr/m_vlsit_csr_i2s.sv:35` |
| 0x110 | `i2s_tx_mask` | `mask` | [31:0] | rw | 0xFFFFFFFF | Slot mask. Bit n enables slot n; a masked slot is skipped: no word is taken from or put into the FIFO, and a transmit slot sends zero or releases the line. | `rtl/csr/m_vlsit_csr_i2s.sv:36` |
| 0x114 | `i2s_tx_fifo` | `wm` | [11:0] | rw | 0x4 | Watermark. The watermark cause and the DMA request are active while the number of words in the FIFO is at or below this value. | `rtl/csr/m_vlsit_csr_i2s.sv:37` |
| 0x118 | `i2s_tx_sts` | `busy` | [0] | ro | 0x0 | Unit busy. High while the unit is running or finishing a frame. | `rtl/csr/m_vlsit_csr_i2s.sv:38` |
| 0x118 | `i2s_tx_sts` | `empty` | [1] | ro | 0x1 | FIFO empty flag. High when the logical FIFO of the unit holds no word at all. | `rtl/csr/m_vlsit_csr_i2s.sv:38` |
| 0x118 | `i2s_tx_sts` | `full` | [2] | ro | 0x0 | FIFO full flag. High when the logical FIFO of the unit has no room for another word. | `rtl/csr/m_vlsit_csr_i2s.sv:38` |
| 0x118 | `i2s_tx_sts` | `sync` | [4] | w1c | 0x0 | Frame sync error of this unit. An external frame sync arrived while a frame was running. | `rtl/csr/m_vlsit_csr_i2s.sv:38` |
| 0x118 | `i2s_tx_sts` | `hung` | [5] | w1c | 0x0 | Hung clock of this unit. No bit clock or frame sync arrived within the timeout. | `rtl/csr/m_vlsit_csr_i2s.sv:38` |
| 0x118 | `i2s_tx_sts` | `level` | [27:16] | ro | 0x0 | FIFO level. Number of words in the logical FIFO of all lines. | `rtl/csr/m_vlsit_csr_i2s.sv:38` |
| 0x11C | `i2s_tx_data` | `data` | [31:0] | wo | 0x0 | Transmit data. Each write pushes one word. The order is slot by slot over the enabled slots, and inside a slot line 0 first and then the other lines. | `rtl/csr/m_vlsit_csr_i2s.sv:39` |
| 0x120 | `i2s_tx_tmo` | `tmo` | [15:0] | rw | 0x0 | Timeout. When the unit is running and no bit clock edge or frame sync arrives for this time, the hung cause is raised. | `rtl/csr/m_vlsit_csr_i2s.sv:40` |
| 0x200 | `i2s_rx_ctrl` | `en` | [0] | rw | 0x0 | Receive enable. Starts the unit with the configuration latched at the rising edge of this bit; clearing it stops the unit at the end of the running frame. | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x200 | `i2s_rx_ctrl` | `srst` | [1] | wo | 0x0 | Receive soft reset. Writing 1 resets the unit, its FIFO and its status; the configuration keeps its values and the bit clears itself. | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x200 | `i2s_rx_ctrl` | `flush` | [2] | wo | 0x0 | Receive FIFO flush. Writing 1 empties the FIFO of the unit and clears its error latch; the bit clears itself. | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x200 | `i2s_rx_ctrl` | `role` | [4] | rw | 0x0 | Receive role. Master generates the bit clock and frame sync from the master clock; slave follows the external ones. | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x200 | `i2s_rx_ctrl` | `shr` | [5] | rw | 0x0 | Share clock. The unit uses the bit clock and frame sync of the other unit instead of its own. | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x200 | `i2s_rx_ctrl` | `ondem` | [6] | rw | 0x0 | On-demand frame start. A master starts a frame only when the FIFO holds a whole frame of data (transmit) or has room for it (receive). | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x200 | `i2s_rx_ctrl` | `auto` | [7] | rw | 0x0 | Auto restart. After an underrun or overrun the unit resumes by itself at the start of the first frame for which the FIFO is ready; otherwise it stays in the err | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x200 | `i2s_rx_ctrl` | `tri` | [8] | rw | 0x0 | Release masked slots. Present for a uniform layout; it has no effect in the receiver. | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x200 | `i2s_rx_ctrl` | `dma` | [9] | rw | 0x0 | DMA request enable. Connects the watermark condition of the FIFO to the DMA request output. | `rtl/csr/m_vlsit_csr_i2s.sv:41` |
| 0x204 | `i2s_rx_frame` | `fmt` | [2:0] | rw | 0x1 | Frame format. Selects one of the ready-made frame formats; custom uses the sync register. | `rtl/csr/m_vlsit_csr_i2s.sv:42` |
| 0x204 | `i2s_rx_frame` | `align` | [3] | rw | 0x0 | Sample alignment in the FIFO word. Chooses whether a sample sits in the low or the high bits of the 32-bit word. | `rtl/csr/m_vlsit_csr_i2s.sv:42` |
| 0x204 | `i2s_rx_frame` | `pack` | [4] | rw | 0x0 | Packing. Puts two 16-bit samples in one FIFO word, first sample in the low half. | `rtl/csr/m_vlsit_csr_i2s.sv:42` |
| 0x204 | `i2s_rx_frame` | `nslot` | [13:8] | rw | 0x2 | Slots per frame. Number of time slots in one frame; a stereo I2S frame has 2. | `rtl/csr/m_vlsit_csr_i2s.sv:42` |
| 0x204 | `i2s_rx_frame` | `slot_w` | [21:16] | rw | 0x20 | Slot width. Number of bit clocks of one slot. | `rtl/csr/m_vlsit_csr_i2s.sv:42` |
| 0x204 | `i2s_rx_frame` | `data_w` | [29:24] | rw | 0x20 | Data width. Number of valid sample bits at the start of a slot, most significant bit first; the rest of the slot is zero (transmit) or ignored (receive). | `rtl/csr/m_vlsit_csr_i2s.sv:42` |
| 0x208 | `i2s_rx_sync` | `sync_w` | [5:0] | rw | 0x1 | Frame sync width. Number of bit clocks the frame sync is active at the start of a frame. | `rtl/csr/m_vlsit_csr_i2s.sv:43` |
| 0x208 | `i2s_rx_sync` | `fsp` | [8] | rw | 0x0 | Frame sync polarity. Selects the active level of the frame sync. | `rtl/csr/m_vlsit_csr_i2s.sv:43` |
| 0x208 | `i2s_rx_sync` | `fse` | [9] | rw | 0x1 | Frame sync early. Chooses whether the frame sync starts one bit clock before the first bit or together with it. | `rtl/csr/m_vlsit_csr_i2s.sv:43` |
| 0x208 | `i2s_rx_sync` | `bpol` | [12] | rw | 0x0 | Bit clock polarity. Selects the clock edge that launches data and the edge that samples it. | `rtl/csr/m_vlsit_csr_i2s.sv:43` |
| 0x20C | `i2s_rx_clk` | `div` | [15:0] | rw | 0x2 | Bit clock divider. Number of master clock cycles in each half period of the bit clock, so the bit clock is the master clock divided by twice this value. | `rtl/csr/m_vlsit_csr_i2s.sv:44` |
| 0x210 | `i2s_rx_mask` | `mask` | [31:0] | rw | 0xFFFFFFFF | Slot mask. Bit n enables slot n; a masked slot is skipped: no word is taken from or put into the FIFO, and a transmit slot sends zero or releases the line. | `rtl/csr/m_vlsit_csr_i2s.sv:45` |
| 0x214 | `i2s_rx_fifo` | `wm` | [11:0] | rw | 0x4 | Watermark. The watermark cause and the DMA request are active while the number of words in the FIFO is at or above this value. | `rtl/csr/m_vlsit_csr_i2s.sv:46` |
| 0x218 | `i2s_rx_sts` | `busy` | [0] | ro | 0x0 | Unit busy. High while the unit is running or finishing a frame. | `rtl/csr/m_vlsit_csr_i2s.sv:47` |
| 0x218 | `i2s_rx_sts` | `empty` | [1] | ro | 0x1 | FIFO empty flag. High when the logical FIFO of the unit holds no word at all. | `rtl/csr/m_vlsit_csr_i2s.sv:47` |
| 0x218 | `i2s_rx_sts` | `full` | [2] | ro | 0x0 | FIFO full flag. High when the logical FIFO of the unit has no room for another word. | `rtl/csr/m_vlsit_csr_i2s.sv:47` |
| 0x218 | `i2s_rx_sts` | `sync` | [4] | w1c | 0x0 | Frame sync error of this unit. An external frame sync arrived while a frame was running. | `rtl/csr/m_vlsit_csr_i2s.sv:47` |
| 0x218 | `i2s_rx_sts` | `hung` | [5] | w1c | 0x0 | Hung clock of this unit. No bit clock or frame sync arrived within the timeout. | `rtl/csr/m_vlsit_csr_i2s.sv:47` |
| 0x218 | `i2s_rx_sts` | `level` | [27:16] | ro | 0x0 | FIFO level. Number of words in the logical FIFO of all lines. | `rtl/csr/m_vlsit_csr_i2s.sv:47` |
| 0x21C | `i2s_rx_data` | `data` | [31:0] | ro | 0x0 | Receive data. Each read pops one word. The order is slot by slot over the enabled slots, and inside a slot line 0 first and then the other lines. | `rtl/csr/m_vlsit_csr_i2s.sv:48` |
| 0x220 | `i2s_rx_tmo` | `tmo` | [15:0] | rw | 0x0 | Timeout. When the unit is running and no bit clock edge or frame sync arrives for this time, the hung cause is raised. | `rtl/csr/m_vlsit_csr_i2s.sv:49` |

## 7. Software sequence (basic configuration)

Example: stereo transmit master, 32-bit slots, 48 kHz from a 12.288 MHz master clock.

| Step | Action | Register / offset | Value | Wait or condition | Purpose | Evidence |
|---|---|---|---|---|---|---|
| 1 | read | `i2s_version` 0x0, `i2s_cap` 0x4 | - | none | Identify the build | specification S01 |
| 2 | write | `i2s_tx_frame` 0x104 | 0x20200201 | `en` = 0 | Philips format, 2 slots, 32-bit slot and data | specification S02 |
| 3 | write | `i2s_tx_clk` 0x10C | 0x2 | `en` = 0 | Bit clock 3.072 MHz | specification S04 |
| 4 | write | `i2s_tx_fifo` 0x114 | 0x4 | none | Watermark | specification S06 |
| 5 | write | `i2s_irq_en` 0x14 | 0x3 | none | Watermark and underrun interrupts | specification S09 |
| 6 | write | `i2s_tx_data` 0x11C | samples | FIFO not full | Prefill, left word first | specification S10 |
| 7 | write | `i2s_tx_ctrl` 0x100 | 0x91 | none | Master, auto restart, enable | specification S07, S11 |
| 8 | write | `i2s_tx_data` 0x11C | samples | watermark interrupt | Refill | specification S12 |
| 9 | write, poll | `i2s_tx_ctrl` 0x100, `i2s_sts` 0xC | 0x90 | `tx_busy` = 0 | Stop, then flush | specification S14 |

## 8. Requirement and modification analysis

### 8.1 Requirement

Version 1.1 corrects the approved defects of section 8.9 and adds nine features. With every new field at its reset value, software written for version 1.0 keeps working. The only intended behavior changes for such software are the defect corrections, in particular the recovery after an underrun or overrun with `auto` = 1.

| Item | Required behavior |
|---|---|
| F-01 | With `auto` = 1 and `ondem` = 0, a running unit never stops the bit clock or the frame sync because of an underrun or overrun. The FIFO is used in **whole frames only**: at each frame start a transmitter takes the frame if the FIFO holds all its words, and otherwise sends a complete frame of zeros and takes no word. A receiver stores a frame only if the FIFO has room for all its words, and otherwise drops the complete frame. The cause is set once at the first skipped frame of each event. |
| F-02 | With `tri` = 1 the data output enable is low whenever the unit does not own the line: no frame, early frame sync bit, error state, masked slot. With `padz` = 1 it is also low after the data width. |
| F-03 | `mute` = 1 sends zeros from the next frame boundary while words are still taken. The receive silence detector sets `rx_sil` when all enabled samples were zero for `nfrm` consecutive frames; it is set again only after a nonzero sample. |
| F-04 | `mono` = 1: a transmitter takes one word per line and frame and sends it in every enabled slot. A receiver stores only the first enabled slot. Packing is ignored. |
| F-05 | `sext` = 1 with right alignment: the unused upper bits of the word, or of each half with packing, repeat the sign bit. |
| F-06 | A disabled data line takes and stores no words. A disabled transmit line sends zeros. Level, full flag and word order count the enabled lines only. A write to the line register flushes that FIFO. |
| F-07 | `lpbk` = 1: the receiver takes the transmit data internally and all serial output enables are low. Use: transmitter master, receiver with `shr` = 1. |
| F-08 | `grp` = 1 in both units: both leave the stopped state in the same master clock cycle, after both are enabled. |
| F-09 | New outputs `o_int_i2s_tx` and `o_int_i2s_rx`. The unit causes go to their own output; the shared causes `sync`, `hung` and `frm` go to both. `o_int_i2s` stays the OR of all causes. |

Not included: sending the last sample instead of zeros (mentioned in the review), and Groups B and C of the review.

### 8.2 Mapping to the RTL

| Requirement item | Module | Code region | Why this location | Evidence |
|---|---|---|---|---|
| F-01, BUG-001, BUG-008 | `m_vlsit_i2s_frame` | Error exit of the FSM, `reg_rec`, launch description and sample context | The engine knows the frame boundary and already receives the whole-frame flag `i_fifo_ok` | `rtl/m_vlsit_i2s_frame.sv:462`, `:591` |
| F-01 | `m_vlsit_i2s_txser`, `m_vlsit_i2s_rxdes` | Pop and push conditions | A skipped frame must neither pop nor push | `rtl/m_vlsit_i2s_txser.sv:91`, `rtl/m_vlsit_i2s_rxdes.sv:86` |
| BUG-003 | `m_vlsit_i2s_txfifo`, `m_vlsit_i2s_rxfifo` | Thresholds of the ready and room flags | The special case for large frames is there | `rtl/m_vlsit_i2s_txfifo.sv:173`, `rtl/m_vlsit_i2s_rxfifo.sv:203` |
| F-02, BUG-002 | `m_vlsit_i2s_txser` | `w_oe_nxt` | Single equation of the output enable | `rtl/m_vlsit_i2s_txser.sv:108` |
| F-03 | `m_vlsit_i2s_txser`, `m_vlsit_i2s_rxdes`, `m_vlsit_i2s_cfgsync` | Serial bit gate; new zero-frame counter; one more level crossing | Data are visible there | `rtl/m_vlsit_i2s_txser.sv:131` |
| F-04 | `m_vlsit_i2s_frame`, `m_vlsit_i2s_txser`, `m_vlsit_i2s_rxdes` | Word count per frame; held word; push condition | The held word of the packing path is reused | `rtl/m_vlsit_i2s_frame.sv:317` |
| F-05 | `m_vlsit_i2s_rxdes` | `w_word`, `w_half` | Alignment is done there | `rtl/m_vlsit_i2s_rxdes.sv:146` |
| F-06 | `m_vlsit_i2s_regctl`, both FIFOs, serializer, deserializer | Line pointers, level and capacity, empty and full reduction | Each of them treats all lines as one group today | `rtl/m_vlsit_i2s_regctl.sv:210` |
| F-07 | `m_vlsit_i2s_rxdes`, `m_vlsit_apb_i2s_top` | Data source after the input synchronizer; pin enables | The internal clock path of `shr` already exists | `rtl/m_vlsit_i2s_frame.sv:354` |
| F-08 | `m_vlsit_i2s_frame`, `m_vlsit_i2s_cfgsync` | Snapshot take in the OFF state | Both snapshots are visible in the same clock domain | `rtl/m_vlsit_i2s_frame.sv:509` |
| F-09 | `m_vlsit_i2s_irq` | Output flops | The masked status is there | `rtl/m_vlsit_i2s_irq.sv:91` |
| BUG-004 | `m_vlsit_apb_i2s_top` | Elaboration checks | Only the top sees all parameters | `rtl/m_vlsit_apb_i2s_top.sv:20` |

### 8.3 Strategies (at most three, ranked, one recommended)

| Strategy | Functional coverage | RTL change size | Software-flow impact | New module | Interface and compatibility | Risk |
|---|---|---|---|---|---|---|
| A (recommended): whole-frame access; `auto` = 1 is corrected in place | All items; frame grid and slot order are both kept | About 700 lines added and 170 deleted, 11 RTL files | None for existing sequences; new steps only for new features | none | Two new outputs, three new parameters; registers only added | Software must provide a whole frame before the frame starts; a frame larger than the FIFO is the exception described below |
| B: as A, but `auto` = 1 keeps its old behavior and a new control bit selects the corrected one | All items, but BUG-001 and BUG-008 stay in the default | About 40 lines more | Every driver must set the new bit | none | Bit-exact 1.0 behavior by default | The defect stays active for everyone who does not know the new bit |
| C: frames are still taken word by word; a debt counter discards the late words of a broken frame | F-01 also for frames larger than the FIFO | About 80 lines more | None | none | As A | A receiver would need filler words; more states to verify |

Behavior of strategy A that needs attention:

1. **Frame larger than the FIFO.** The ready threshold is limited to the FIFO depth (BUG-003). Such a frame starts when the FIFO is full (refined during the implementation: after an error only, see section 9.4). If it then runs empty in the middle of the frame, the rest of the frame is zeros, and the slot order can no longer be guaranteed. The software rule will say: keep the words per line and frame at or below the FIFO depth.
2. **Latency.** A transmitter needs the whole frame in the FIFO at the frame start. Today it needs only the next word.
3. **`auto` = 0 is unchanged.** The unit still stops frames in the error state until a flush, which also removes the leftover words.
4. **On-demand is unchanged.** Holding the next frame is its purpose, so the frame sync may pause there.

### 8.4 Affected files

| Module | File | Code region | Proposed change | Reason |
|---|---|---|---|---|
| `m_vlsit_i2s_frame` | `rtl/m_vlsit_i2s_frame.sv` | FSM, recovery flag, launch and sample outputs, word count, start condition | Stay in RUN on an error with `auto`; admit or skip a frame at its boundary; mono word count; group start | F-01, F-04, F-08, BUG-001, BUG-008 |
| `m_vlsit_i2s_txser` | `rtl/m_vlsit_i2s_txser.sv` | Pop, output enable, serial bit | Skip gate, bus-safe enable, padding release, mute, mono, line enable | F-01 to F-04, F-06, BUG-002 |
| `m_vlsit_i2s_rxdes` | `rtl/m_vlsit_i2s_rxdes.sv` | Input select, word assembly, push | Skip gate, sign extension, mono, line enable, loopback input, silence counter | F-01, F-03 to F-07 |
| `m_vlsit_i2s_cfgsync` | `rtl/m_vlsit_i2s_cfgsync.sv` | Snapshot payload, event vector, level crossings | Payload from 101 to 126 bits with four lines (mono, padz, sext, grp, lpbk, 4 line bits, 16-bit silence limit); fifth event; mute level | All new configuration |
| `m_vlsit_i2s_regctl` | `rtl/m_vlsit_i2s_regctl.sv` | Line pointers, full flag, flush request | Rotate over the enabled lines; capacity of the enabled lines; flush on a line register write | F-06 |
| `m_vlsit_i2s_txfifo` | `rtl/m_vlsit_i2s_txfifo.sv` | Threshold, level | Threshold limited to the depth; level and ready of the enabled lines | F-06, BUG-003 |
| `m_vlsit_i2s_rxfifo` | `rtl/m_vlsit_i2s_rxfifo.sv` | Threshold, push count, level | Same for the receive side | F-06, BUG-003 |
| `m_vlsit_i2s_irq` | `rtl/m_vlsit_i2s_irq.sv` | Cause vector, outputs | Ninth cause; two more registered outputs | F-03, F-09 |
| `m_vlsit_apb_i2s_top` | `rtl/m_vlsit_apb_i2s_top.sv` | Parameters, ports, wiring | Three parameters, two ports, elaboration checks, connections | All |
| `m_vlsit_csr_i2s` | `rtl/csr/m_vlsit_csr_i2s.sv` | Whole file, regenerated | Generated from the version 1.1 workbook, then the existing name adaptation is repeated | 8.7 |
| - | `rtl/filelist.f` | Library section | Add the three missing `000_Common` files | BUG-005 |

Supporting files: `spec/I2S_CSR.json`, `spec/I2S_CSR.xlsx`, `spec/VLSIT_APB_I2S_HDS.md` (requirements, registers, software steps S02, S07 and S14, ASM-022, OP-007, OP-008, section 8 text), and `verification/env` (scripts and testbench).

### 8.5 Style profile

| Convention | Current RTL evidence | Rule applied to the change |
|---|---|---|
| Module and file naming | `m_vlsit_i2s_<function>`, `rtl/m_vlsit_i2s_irq.sv:20` | keep the existing form |
| Reset and clock enable | `always_ff @(posedge clk, negedge rst_n)` with reset on control flops only, `rtl/m_vlsit_i2s_txser.sv:147` | keep; no latch and no gated clock |
| FSM encoding and comments | Typed enum and a comment of the states, `rtl/m_vlsit_i2s_frame.sv:156` | keep; no new state |
| Header and indentation | File header with decisions, two-space indentation, `rtl/m_vlsit_i2s_regctl.sv:1` | keep; prefixes `reg_`, `w_`, `i_`, `o_`, `PARA_`, `LPARA_` |

Format change requested by the user: none.

### 8.6 Minimal-change rationale

- No module and no FSM state is added. The admission of a frame reuses the ready and room flags that exist for the on-demand start.
- Mono reuses the held word of the packing path, and loopback reuses the internal clock path of the shared clock option.
- Every new static option travels in the existing snapshot, so only `mute` needs one more synchronizer.
- The receiver decides to store or skip a frame at its first sample, not at the launch edge. At divider 1 the last word of the previous frame may still be on its way to the FIFO at the launch edge.
- Deliberately unchanged: `m_vlsit_i2s_dmahs`, `m_vlsit_csr_sync`, the divider, the pin synchronizers, the hung timer, the slave ratio of 8, and all shared libraries.
- Remaining limit: a frame sync error in the middle of a received frame can still leave a partial frame in the FIFO. The cause and the unit flag report it, and software must flush, as today.

### 8.7 CSR delta

Checked with `vlsit_csr_info.py diff`: 4 registers added, 7 extended through reserved bits, 18 unchanged, version 1.0 to 1.1, no finding.

| Register | Baseline state | New state | Offset | Free-range evidence | Policy | Approval |
|---|---|---|---|---|---|---|
| `i2s_version` | minor 0 | minor 1 | 0x0 | - | approved-change | approved 2026-12-23 |
| `i2s_ctrl` | bit 8 reserved | `lpbk` [8] rw, reset 0 | 0x8 | reserved bits | approved-change | approved 2026-12-23 |
| `i2s_irq_raw`, `i2s_irq_en`, `i2s_irq_inj`, `i2s_irq_sts` | bit 8 reserved | `rx_sil` [8], reset 0 | 0x10 to 0x1C | reserved bits | approved-change | approved 2026-12-23 |
| `i2s_tx_ctrl` | bits 31:10 reserved | `mono` [10], `mute` [11], `padz` [12], `grp` [13], rw, reset 0 | 0x100 | reserved bits | approved-change | approved 2026-12-23 |
| `i2s_rx_ctrl` | bits 31:10 reserved | `mono` [10], `sext` [11], `grp` [13], rw, reset 0 | 0x200 | reserved bits | approved-change | approved 2026-12-23 |
| `i2s_cap2` | absent | `line` [0], `aud` [1], `lpbk` [2], ro | 0x20 | free from 0x20 to 0xFC | added-free | approved 2026-12-23 |
| `i2s_tx_line` | absent | `en` [3:0] rw, reset 0xF | 0x124 | free from 0x124 to 0x1FC | added-free | approved 2026-12-23 |
| `i2s_rx_line` | absent | `en` [3:0] rw, reset 0xF | 0x224 | free from 0x224 | added-free | approved 2026-12-23 |
| `i2s_rx_sil` | absent | `nfrm` [15:0] rw, reset 0 (off) | 0x228 | free from 0x224 | added-free | approved 2026-12-23 |

New build parameters, each 0 or 1 with default 1: `PARA_I2S_LINE_EN` (F-06), `PARA_I2S_AUD_EN` (F-03, F-04, F-05) and `PARA_I2S_LPBK_EN` (F-07). F-01, F-02, F-08 and F-09 are always present.

Generator check: the baseline workbook was regenerated in the session folder with the current APB-CSR-Generator 3.7. After the name adaptation that the delivered file already has (`w_addr`, `w_wdata`, `w_wstrb` to `reg_*`, and `m_csr_sync` to `m_vlsit_csr_sync`), only comments and indentation differ from the delivered 3.6 file. A regeneration therefore adds no hidden behavior change. The workbook of version 1.1 is written after approval, and the 1.0 workbook stays available in the git history.

### 8.8 Software-sequence delta

The sequence of section 7 is unchanged. Additions:

| Step | Change | Reason |
|---|---|---|
| S01 | Read `i2s_cap2` when the version is 1.1 or later | New options |
| S02 | New rule: words per line and frame at or below the FIFO depth | BUG-003, F-01 |
| S07 | Optional `mono`, `mute`, `padz`, `sext`, `grp`; write `i2s_*_line` before the first data word | New options |
| S11 | With `grp` = 1 the units start after the second enable | F-08 |
| S14 | Poll `busy` with a time-out, then write `srst` | BUG-007 |

The addresses 0x20, 0x124, 0x224 and 0x228 returned an error response in version 1.0 and are registers in version 1.1.

### 8.9 Pre-existing defects

All behaviors in this table except BUG-004 to BUG-006 were measured on the unchanged RTL.

PD-nnn is the number of the defect in this report; BUG-nnn with the same digits is its entry in `bug_report/vlsit_apb_i2s_rtl_change.md`. All other text uses the BUG number.

| ID | RTL evidence | Observed behavior | Required behavior | Evidence | Status | Decision date |
|---|---|---|---|---|---|---|
| PD-001 (BUG-001) | `rtl/m_vlsit_i2s_frame.sv:591` | Master with `auto` = 1: 5 of 8 frame starts were off the 128-cycle frame grid after one underrun | Restart at a frame boundary (REQ-FUNC-014, REQ-FUNC-015) | Probe with three refill times | CONFIRMED | 2026-12-23 |
| PD-002 (BUG-002) | `rtl/m_vlsit_i2s_txser.sv:108` | With `tri` = 1 the output enable was high in 1000 of 1000 cycles without a frame, both while waiting and in the error state | Line released when the unit does not own it | Probe | CONFIRMED | 2026-12-23 |
| PD-003 (BUG-003) | `rtl/m_vlsit_i2s_txfifo.sv:173`, `rtl/m_vlsit_i2s_rxfifo.sv:203` | 32 slots with depth 16 and on-demand: the FIFO was full and no frame started; 16 slots started | A frame starts or the limit is documented | Probe | CONFIRMED | 2026-12-23 |
| PD-004 (BUG-004) | `rtl/m_vlsit_apb_i2s_top.sv:20` | No elaboration check exists | Illegal parameters rejected (REQ-PARAM-001) | Source search | CONFIRMED | 2026-12-23 |
| PD-005 (BUG-005) | `rtl/filelist.f` | Three `000_Common` files are missing; the build works only if they are added by hand | Complete file list | Source; the baseline build needed the three files | CONFIRMED | 2026-12-23 |
| PD-006 (BUG-006) | `verification/env/verificationbuild.sh` | Scripts use old folder names and the tool paths of another machine | Runnable environment | Source; the baseline needed new scripts | CONFIRMED | 2026-12-23 |
| PD-007 (BUG-007) | `rtl/m_vlsit_i2s_frame.sv:533` | Slave disabled with a dead bit clock: `busy` still 1 after 20000 cycles; soft reset clears it | Documented recovery | Probe | CONFIRMED | 2026-12-23 |
| PD-008 (**BUG-008**) | `rtl/m_vlsit_i2s_frame.sv:591`, `rtl/m_vlsit_i2s_txser.sv:91` | **New.** After an underrun in the middle of a frame with `auto` = 1, the late words of that frame become the first slots of the next one. In the stereo probe all 10 later samples were in the wrong channel, and nothing corrects it until a flush. A receive overrun does the same: 7 of 23 words were in the wrong slot position | Slot order kept (INV-001, REQ-FUNC-012) | Probes for both directions; the existing tests check only the word order | CONFIRMED | 2026-12-23 |
| PD-009 (BUG-009) | `rtl/m_vlsit_i2s_frame.sv`, flop `reg_mbclk` (version 1.0 and 1.1) | **New, found by TEST-033.** Master with divider 1, inverted bit clock and an active-low frame sync: the idle level of the frame sync is not visible before the first frame, so a receiver misses that frame. All later frames are correct | A receiver can detect the first frame | Loopback probe on both versions | CONFIRMED | 2026-12-23: keep as a documented limitation, no RTL change |
| PD-010 (BUG-010) | `rtl/m_vlsit_i2s_cfgsync.sv:171-188`, `rtl/m_vlsit_i2s_frame.sv:599-604` (version 1.0 and 1.1) | **New, found by TEST-040.** A running unit is disabled, enabled with configuration B, disabled and enabled with configuration C, all before its frame ends. It then runs with B; C waits in the handshake until the next stop. One enable during the stop works | Every enable latches the configuration (REQ-FUNC-002); the comment in the RTL says that the last configuration wins | TEST-040: frame period 256 instead of 128 master clocks in both units, all seeds and all builds with a master | CONFIRMED | 2026-12-24: corrected with C1 to C4 of plan version 2 |
| PD-011 (BUG-011) | `rtl/m_vlsit_i2s_frame.sv`, `reg_commit` and `w_cont_ok` (version 1.1 measured) | **New, found by a probe.** A master with an early format that is disabled during the last bit of a frame has already activated the frame sync of the next frame. It stops one bit later and does not send that frame | No frame sync without a frame (REQ-FUNC-027 covers only the running frame) | Probe: 34 bit clocks and 2 frame sync starts; 66 bit clocks when the disable comes one bit later | CONFIRMED | 2026-12-24: corrected with C5 of plan version 2 |
| PD-012 (BUG-012) | `rtl/m_vlsit_i2s_frame.sv:661`, `:697`, `:797` (line numbers after plan version 2; version 1.0 not measured) | **Found by TEST-045, cause measured on 2026-12-25.** A master with `auto` = 0 leaves a frame at once when an underrun or overrun occurs. The frame sync falls back and the rest of the frame is missing. At a frame boundary the next frame sync has already started, which is the case found first | A frame follows every frame sync that a master starts (the rule of REQ-FUNC-027, today written for a disable only) | Probe: the last frame is cut in 144 of 144 cases, both units, all six formats | CONFIRMED | 2026-12-25: corrected with D1 to D5 of plan version 3 |
| PD-013 (BUG-013) | `rtl/m_vlsit_i2s_frame.sv:478`, `:801`, `:986` (version 1.1 and the RTL of plan version 4) | **New, found on 2026-12-26.** A unit can take the change of its configuration, or the start of the other unit, for a frame sync edge | A frame starts only with an active edge of the frame sync | Probe judged by the serial device model: 30 of 240 slave starts and 58 of 400 shared-clock cases wrong; 8 of the 58 are BUG-009 | CONFIRMED | Fix RTL (user, 2026-12-26): plan version 5, sections 8.15 and 9.6 |

### 8.10 Test plan

Baseline results on the unchanged RTL (Verilator 5.054, metastability model on, seed 1, default build):

| Test | Result | Checks |
|---|---|---|
| TEST-001 reset and capability | PASS | 25 |
| TEST-018 APB access behavior | PASS | 40 |
| TEST-019 data registers, full and empty | PASS | 7 |
| TEST-003/005 transmit formats | PASS | 126 |
| TEST-004/005 receive formats | PASS | 126 |
| TEST-004 slave at ratio 8 | PASS | 18 |
| TEST-006 data width, alignment, packing | PASS | 240 |
| TEST-007 lines, slot masks, word order | PASS | 144 |
| TEST-008 mask change, tri-state | PASS | 129 |
| TEST-009 transmit underrun | PASS | 14 |
| TEST-010 receive overrun | PASS | 13 |
| TEST-011 watermark causes | PASS | 13 |
| TEST-012 frame sync error, hung clock | PASS | 9 |
| TEST-013 bit clock divider, start and stop | PASS | 126 |
| TEST-014 shared clock, independent units | PASS | 8 |
| TEST-015 on-demand frame start | PASS | 13 |
| TEST-016 interrupt registers | PASS | 106 |
| TEST-017 DMA handshake | PASS | 17 |
| TEST-020 soft reset, flush, reset in operation | PASS | 13 |
| TEST-021 clock ratios and phases | PASS | 70 |
| TEST-022 absent units and features | PASS | 1 |
| TEST-023 configuration of a running unit | PASS | 5 |
| TEST-RND constrained random | PASS | 131 |
| FLOW-001 duplex stream, DMA, interrupts | PASS | 37 |
| **Default build, total** | **PASS** | **1431** |
| Parameter build `lines2` | checks PASS, 1 assertion failure (see below) | 2134 |
| Parameter build `dual` | PASS | 3778 |
| Parameter build `mic` | PASS | 1562 |
| Parameter build `min` | 3 failures | 675 |
| Parameter build `rxonly` | PASS | 794 |
| Parameter build `txonly` | PASS | 856 |
| Parameter build `sync3` | PASS | 1431 |

The suite was built in eight groups to shorten the build. All 48 protocol assertions were exercised at least once over the eight groups of the default build, with no failure. The parameter builds are evaluated by their checks and assertion failures, not by assertion coverage.

Parameter build `lines2` (2 lines, depth 8): all checks pass, but the frame sync assertion SER-02 fails once in TEST-RND. Cause, confirmed with a debug build: a receive master filled the small FIFO after the last test word, set the overrun cause and entered the error state with `auto` = 0, where the frame sync is inactive as specified. The checker does not allow for this state. This is a testbench limitation, not an RTL defect; it is corrected together with BUG-006.

The baseline runs of the parameter builds `dual`, `mic`, `min`, `rxonly`, `txonly` and `sync3` were completed after the approval. All their checks pass. In `min` the assertion SER-01 fails 3 times in the slave test at a clock ratio of 8. This is a limit of the checker: with the random synchronizer delay the data line changes 30.5 ns after the clock edge, the checker allows 30 ns, and the receiver samples at 40 ns. With the random delay off the assertion is hit 476 times without a failure. The minimum clock ratio itself was the open item TBD-001 of the specification (closed on 2026-12-26, DEC-031).

| Test | Kind | What it checks | Requirement item | Expected on baseline | Expected on modified | Source of the expected value |
|---|---|---|---|---|---|---|
| existing suite: TEST-001 to TEST-023, TEST-RND, FLOW-001 | basic | Reset values, registers, formats, FIFOs, interrupts, DMA, clocks | existing behavior | pass | pass | specification 1.0; the version value and the unmapped-address list are parameters of the test |
| TEST-024 frame grid | feature | Frame sync period is constant through underrun and overrun, several refill times, master and shared clock | F-01, BUG-001 | fail | pass | REQ-FUNC-014, REQ-FUNC-015 |
| TEST-025 slot order | feature | Every sample stays in its slot after an error in every slot position; stereo, TDM, packing, 1 to 4 lines | F-01, BUG-008 | fail | pass | INV-001, REQ-FUNC-012 |
| TEST-026 shared bus | feature | Output enable low without a frame, in the error state, in the prelude, in masked slots and in padding | F-02, BUG-002 | fail | pass | section 8.1 |
| TEST-027 large frame | feature | 32 slots with depth 16 start in on-demand and automatic mode | BUG-003 | fail | pass | section 8.3 |
| TEST-028 mute | feature | Zeros from a frame boundary, FIFO still drains, clean return | F-03 | fail | pass | section 8.1 |
| TEST-029 silence | feature | Cause exactly after `nfrm` zero frames, rearmed by a nonzero sample | F-03 | fail | pass | section 8.1 |
| TEST-030 mono | feature | One word in all enabled slots; one word stored per frame | F-04 | fail | pass | section 8.1 |
| TEST-031 sign extension | feature | Widths 8 to 32, both signs, with and without packing | F-05 | fail | pass | section 8.1 |
| TEST-032 line enable | feature | All 15 line masks: order, level, full flag, flush on write | F-06 | fail | pass | section 8.1 |
| TEST-033 loopback | feature | Data returned, pins released, dividers 1 to 8 | F-07 | fail | pass | section 8.1 |
| TEST-034 group start | feature | Both units start in the same cycle for both enable orders; disable while waiting | F-08 | fail | pass | section 8.1 |
| TEST-035 split interrupts | feature | Each cause on the right output | F-09 | fail | pass | section 8.1 |
| TEST-036 illegal builds | feature | Each illegal parameter set is rejected | BUG-004 | fail | pass | specification section 8 |
| TEST-037 dead clock recovery | basic | Time-out and soft reset end `busy` | BUG-007 | pass | pass | specification S14 as changed |

Validation commands: the build and run scripts of `verification/env` for the suite on both RTL trees; the seven parameter builds of the existing regression plus one with the three new parameters at 0; three metastability seeds and the synthesis branch; Verilator lint compared with the baseline (no new diagnostic); at least one injected bug per feature; `vlsit_rtl_change_metrics.py compare`. CDC, synthesis and timing stay NOT RUN unless a tool is provided.

### 8.11 Budget and approval

| Item | Value |
|---|---|
| Change budget | 25 % of the baseline RTL code lines (estimate: about 22 %) |
| Baseline RTL code lines | 4019 |
| Maximum files changed | 11 in `rtl/` |
| New modules | none |
| Register policy | existing registers unchanged; new registers at free addresses, new fields in reserved bits |

Order of the work: verification environment and file list; F-01 with BUG-001, BUG-003 and BUG-008; F-02; register block; F-03 to F-05; F-06; F-07 to F-09; elaboration checks; full regression and documents. The suite runs after each step.

Decisions in this approval (all proposals approved on 2026-12-23):

| Decision | Proposal |
|---|---|
| Correct `auto` = 1 for everyone, or keep the old behavior behind a new bit | Correct it (strategy A) |
| BUG-001, BUG-008 | Confirm; fix with F-01 |
| BUG-002 | Confirm; fix with F-02 |
| BUG-003 | Confirm; limit the threshold to the FIFO depth and add the software rule |
| BUG-004, BUG-005, BUG-006 | Confirm; add the checks, complete the file list, repair the test environment including the SER-02 checker limit |
| BUG-007 | Confirm; correct the documents only, no RTL change |
| Parameter combinations that the specification calls illegal but the RTL handles safely: tri-state without a transmitter, on-demand without the divider | Accept them and correct the specification, because the existing regression builds use them; reject every other illegal combination |

Do you approve plan version 1, including the listed RTL files, the defect decisions, the proposed behavior, the tests, and
the validation commands? Reply APPROVE, REVISE, or STOP.

Answer of the user on 2026-12-23: APPROVE.

### 8.12 Plan version 2: correction of BUG-010 and BUG-011

This section is complete on its own. Line numbers refer to the RTL of commit `91dfab2`. Statements marked *measured* come from the tests and the probe of 2026-12-24; all others are derived from the RTL. The text is the plan as approved; the results are in section 9.

**Requirement**

| Defect | Behavior after the correction |
|---|---|
| BUG-010 | After any sequence of disables and enables, the unit finishes its running frame, stops, and starts with the register values present at that start, which are those of the last enable. This holds for every ratio of the two clocks |
| BUG-011 | A master sends a complete frame for every frame sync that it starts |

**Cause of BUG-010**

1. *Measured:* the first new enable sends its snapshot while the unit still runs (`m_vlsit_i2s_cfgsync.sv:171`). The engine takes a snapshot only in OFF, so that snapshot waits there. The second enable is remembered in `reg_snap_again` and is sent only after the first was taken, when the unit already runs again.
2. *Derived, not measured:* the enable crosses to the master clock domain as a plain level (`u_sync_en`). A low time shorter than one master clock cycle can be missed. With the clocks of FEAT-014 (100 MHz bus, 12.288 MHz master clock, 81 ns), a disable and an enable a few bus cycles apart are enough. The engine then never stops, and even a single new configuration stays unused until the next disable that is seen.

**Cause of BUG-011** (*measured*). In the early formats the frame sync of the next frame rises or falls with the last bit of the running frame. The engine decides this with `w_go_now` and keeps the decision in `reg_commit`. At the end of that bit it ignores the decision when the enable has fallen: the state STOP goes to OFF, and RUN needs `i_en` (`m_vlsit_i2s_frame.sv:641-649`).

**Strategies**

| Rank | Strategy | Coverage | RTL change | Software | Risk |
|---|---|---|---|---|---|
| **A, recommended** | Hold a new enable in the APB domain until the unit has stopped; honor the committed frame | Both defects, all clock ratios | about 20 lines in 2 files, 1 flop per unit | none | Low to medium: start and stop move by one APB cycle |
| B | Correct BUG-011 only; make "poll busy before a new enable" a mandatory software rule | BUG-011; BUG-010 stays as a limitation | about 5 lines in 1 file | One new rule | Low |
| C | No RTL change; document both as limitations | none | none | One new rule; receivers must tolerate a frame sync without a frame | None for the RTL |

**Proposed change, strategy A**

| ID | File and place | Change | Why |
|---|---|---|---|
| C1 | `rtl/m_vlsit_i2s_cfgsync.sv:170`, `w_snap_idle` | Also require the synchronized busy level (`o_busy`) to be low | A snapshot is sent only to a stopped unit, so its payload holds the newest register values |
| C2 | same file, `:171` and `p_ff_snap_pend` | A remembered enable is sent only while `i_en` is 1 and is dropped when `i_en` falls | A unit that is disabled for good is not started once more |
| C3 | same file, `u_sync_en` | New flop `reg_en_req`: the enable, held at 0 while a remembered enable waits. It replaces `i_en` at the synchronizer input | The engine sees the disable for as long as it needs, at any clock ratio. The gate is registered, so the synchronizer input has no combinational logic |
| C4 | same file, `u_ahs4_snap.i_ack` | Drive it with the existing flop `reg_snap_taken` instead of `w_snap_ack_dst` | The acknowledge then leaves the master domain in the same cycle as busy. Without it, there is a gap of one master clock cycle in which the handshake looks finished and busy is not visible yet; C1 alone would let an enable through |
| C5 | `rtl/m_vlsit_i2s_frame.sv:641-649` | New term `w_commit_run` = master, early format and `reg_commit`. At the end of a frame, STOP goes to OFF only without it, and the next frame follows with `i_en` or with it | The announced frame is sent; in its first bit the commit falls, so exactly one frame follows |

**What changes for a user of the IP**

- Registers, ports, parameters and the documented software sequence: no change. Section 8.7 does not change, and the version register stays 1.1, because no register changes and version 1.1 has not been pushed.
- Start and stop take one APB clock cycle longer.
- After a quick disable and enable, the pause between the old and the new stream becomes longer: the snapshot now travels after the stop, not before it (a few cycles of each clock).
- A disable during the last bit of a frame sends one more frame, as a disable one bit later already does. When the transmit FIFO is empty at that moment, this frame is zeros and sets the underrun cause.
- A slave whose bit clock has stopped stays in STOP after a quick disable and enable. The soft reset of step S14 then starts it with the new configuration.

**Budget**: 2 RTL files, no new module, no new FSM state, 2 flops in total, at most 30 changed code lines. Deliberately unchanged: the handshake library, the mask crossing, `m_vlsit_i2s_regctl` and the software busy flag. Not covered: a receiving master whose overrun (`auto` = 0) falls on the frame boundary may also stop after a started frame sync; this was neither measured nor analysed in detail. TEST-045 will look at it, and a finding is reported, not corrected under this plan.

**Tests** (*basic*: must pass before and after; *feature*: must fail before and pass after)

| Test | Kind | Content |
|---|---|---|
| TEST-040, present | feature | Two new enables while stopping, both units |
| TEST-040, extended | feature | The same with an APB clock five times faster than the master clock, so that the low time of the enable is shorter than one master clock cycle; one and two new enables |
| TEST-040, extended | feature | From the stopped state: enable, then disable and enable after 0 to 60 APB cycles, to cross the gap that C4 closes |
| TEST-040, extended | basic | Enable, disable and stay disabled: the unit stops and does not start again; soft reset and group start with a waiting enable |
| TEST-045, new | feature | Disable a master at every bit of a frame, all formats, both units: the number of frame syncs equals the number of complete frames |
| Groups A to M | basic | Complete regression: 3 seeds, synthesis branch, 8 parameter builds, illegal builds |
| Injected bugs | - | The 38 present ones and four new ones, each removing C1, C3, C4 or C5 |

Validation commands: `verificationregress.sh`, `verificationrun_mutants.sh`, `verificationrun_wf.sh`, the coverage build, `vlsit_ip_verify.py lint-diff`, `vlsit_rtl_check.py check`, `vlsit_rtl_change_metrics.py compare`. Figures whose start or stop moves by a cycle, for example WF-008, are redrawn. The specification (OP-001, REQ-FUNC-002, REQ-FUNC-027, REQ-CDC-002), the verification guide and this report are updated.

**Decisions in this approval**

| Decision | Proposal |
|---|---|
| BUG-010 | Confirm; correct with C1 to C4 |
| BUG-011 | Confirm; correct with C5 |
| Version number | Keep 1.1 |

Do you approve plan version 2, including the listed RTL files, the defect decisions, the proposed behavior, the tests, and
the validation commands? Reply APPROVE, REVISE, or STOP.

Answer of the user on 2026-12-24: APPROVE.

### 8.13 Plan version 3: correction of BUG-012

This section is complete on its own. Line numbers refer to the committed RTL after plan version 2. The measurements are from 2026-12-25: a probe on the committed RTL and on a trial copy outside the repository. The text is the plan as approved; the results are in section 9.

**Requirement**

A master with automatic restart off sends a complete frame for every frame sync that it starts, also when an underrun or overrun occurs in the frame. After that frame it enters the error state and sends no frame sync until a flush.

**What was measured on the committed RTL**

The report of BUG-012 described one extra frame sync at the frame boundary. That is only one form of the defect. Per row: six formats and the dividers 1, 2 and 4, two slots of 16 data bits, FIFO depth 16.

| Unit and place of the error | Slot width | Last frame cut |
|---|---|---|
| Transmitter, underrun in the first slot | 16 and 32 | 36 of 36 |
| Transmitter, underrun in the last slot | 16 and 32 | 36 of 36 |
| Receiver, overrun in the first slot | 16 and 32 | 36 of 36 |
| Receiver, overrun in the last slot | 16 and 32 | 36 of 36 |

Example, format 1, divider 4, slot width 16: the frame sync of a receiving master is active for 8 instead of 128 master clock cycles after an overrun in the last slot, and that of a transmitting master for 9 instead of 128 after an underrun in the first slot.

**Cause.** An error in RUN sets `w_err_run` (`m_vlsit_i2s_frame.sv:661`), the state goes to ERR in the next cycle (`:697`), and ERR drives the frame sync inactive (`:797`). Nothing looks at the running frame or at `reg_commit`. A receiver sees the error some cycles after the last data bit, when the next frame sync has already started in the early formats and, with divider 1, also in the late ones.

**The expected value in BUG-012 was wrong.** The next frame sync starts before the overrun of the last word is known, so the 18th frame sync cannot be avoided. It is correct when its frame is complete. The number stays 18 after the correction.

**Strategies**

| Rank | Strategy | Coverage | RTL change | Software | Risk |
|---|---|---|---|---|---|
| **A, recommended** | An error marks the running frame; the master finishes it, and an announced next frame too, without FIFO access, and then enters ERR | All 144 measured cases | 14 lines added, 5 deleted in 1 file, no flop (measured on the trial copy) | none | Low to medium: ERR is entered up to two frames later |
| B | The same, only when the next frame sync has already started | The case found first; a frame that is cut in the middle stays | About the same as A, because it needs the same mechanism | none | Low, but a transmitter still cuts its frame at every underrun |
| C | No RTL change; document it as a limitation | none | none | Receivers must tolerate a cut frame after an error; `auto` = 1 avoids it | None for the RTL |

**Proposed change, strategy A.** All changes are in `rtl/m_vlsit_i2s_frame.sv`.

| ID | Place | Change | Why |
|---|---|---|---|
| D1 | `:661` and the state RUN/STOP | For a master with `auto` = 0 an error sets the existing flop `reg_rec` instead of `w_err_run`. A flush clears it. A slave keeps the present path, because it drives no frame sync | `reg_rec` has no function today when `auto` = 0, so no flop is added |
| D2 | `:537`, `w_go_now` | New term `w_err_pend` = `reg_rec` and not `reg_auto` blocks the start of another frame | At most the frame that is already announced follows |
| D3 | `:580`, `w_skip_c`, and `:753`, `reg_skip` | The rest of the marked frame and an announced frame are skipped with the existing skip function | Zeros are sent or data discarded, and the FIFO is not accessed, as in ERR |
| D4 | `:653` | At the end of the frame go to ERR instead of ARM when `w_err_pend` is 1 | The unit then waits for the flush as today |
| D5 | state OFF, configuration load | Clear `reg_rec` | A unit that was disabled with an error pending can start again |

**What changes for a user of the IP**

- Registers, ports, parameters and the software sequence: no change. The version stays 1.1, because it is not pushed yet.
- The underrun or overrun cause is set at the same time as today. The kept words and the sent samples are the same.
- The bit clock and the frame sync go on until the end of the frame. For one or two frames more, the frame-done event and the silence counter see a complete frame.
- With tri-state selected, a transmitter drives zeros in its own slots until the end of the frame. Today it releases the line at once.
- A flush that arrives before the end of the frame cancels the pending error. The unit does not stop then and continues with the next frame on the same frame grid.
- Not changed: a slave; automatic restart on; the frame sync still stops in ERR, so a second unit that shares the clock of this master still stops with it.

**Trial result** (one seed, default build)

| Check | Result |
|---|---|
| Probe | 0 of 144 frames cut |
| Groups B, C, D, E, F, I, J, M | 0 failed checks, 0 assertion failures |
| Lint, 3 builds | The same number of messages of every class as the committed RTL |
| Not done on the trial copy | Groups A, G, H, K, L; seeds 2 and 3; the other parameter builds; the waveforms |

**Budget**: 1 RTL file, no new module, no new FSM state, no new flop, at most 25 changed code lines (added and deleted). The total against version 1.0 becomes about 23.5 % (approved limit 25 %).

**Tests** (*basic*: must pass before and after; *feature*: must fail before and pass after)

| Test | Kind | Content |
|---|---|---|
| TEST-046, new | feature | The probe with checks: underrun and overrun in every slot, both units, all formats, three dividers, slot widths 16 and 32; every frame sync has its complete frame, and none follows until the flush |
| TEST-046 | feature | Flush before the end of the marked frame: the frame grid is kept, and the first new word is in the first slot |
| TEST-046 | basic | The oldest words are kept; disable, soft reset and a new enable with an error pending; the cause is set once |
| TEST-045 | - | Its observation without a check moves to TEST-046 |
| Groups A to M | basic | Complete regression: 3 seeds, synthesis branch, 8 parameter builds, illegal builds |
| Injected bugs | - | The 42 present ones and four new ones that remove D2, D3, D4 or D5 |

Validation commands: `verificationregress.sh`, `verificationrun_mutants.sh`, `verificationrun_wf.sh`, the coverage build, `vlsit_ip_verify.py lint-diff`, `vlsit_rtl_check.py check`, `vlsit_rtl_change_metrics.py compare`. A figure is redrawn only when its check fails.

Files outside the RTL: the testbench and the injected-bug list; the specification (REQ-FUNC-014, REQ-FUNC-015, REQ-FUNC-027, the FSM table and its figure, OP-007, OP-008, ERR-001, ERR-003, TEST-046, traceability); the verification guide; the coverage report; the bug report with its summary, where BUG-010 and BUG-011 are also closed; and this report.

**Decisions in this approval**

| Decision | Proposal |
|---|---|
| BUG-012 | Confirm with the wider description; correct with D1 to D5 |
| Version number | Keep 1.1 |

Do you approve plan version 3, including the listed RTL file, the defect decision, the proposed behavior, the tests, and
the validation commands? Reply APPROVE, REVISE, or STOP.

Answer of the user on 2026-12-25: APPROVE.

### 8.14 Plan version 4: scan control of the resets and 600 MHz APB clock

The plan and the measurements are in `review/I2S_dft_clock_reset_600mhz_review.md`, section 3. Approved by the user on 2026-12-26 ("Approve the plan"). Implemented in commit `7edbe6c`; the results are in section 9.5.

### 8.15 Plan version 5: correction of BUG-013

Status: approved by the user on 2026-12-26 ("APPROVE") and implemented in commit `7edbe6c`; section 9.6 has the results. The text below is the plan as it was approved. Line numbers refer to `rtl/m_vlsit_i2s_frame.sv` in the working tree of plan version 4. The measurements are from 2026-12-26, with a trial copy outside the repository.

**Requirement**

A unit starts a frame only with an active edge of the frame sync that occurs after its configuration is loaded. The level at that moment, the pins that it does not use and the start of the other unit are not an edge.

**What was measured** (default build, seed 1; wrong cases of all cases)

| Case | Present RTL | Trial with A only | Trial with A and B |
|---|---|---|---|
| Slave receiver enabled while the external master runs, format 4 (PCM long) | 26 of 48 | 0 of 48 | 0 of 48 |
| The same, formats 3 and 5 | 4 of 96 | 0 of 96 | 0 of 96 |
| The same, formats 1 and 2 | 0 of 96 | 0 of 96 | 0 of 96 |
| Loopback, receiver on the transmitter clock and transmitter on the receiver clock; five formats, four pin levels, both clock polarities, dividers 1, 2 and 6 | 58 of 400 | 6 of 120 (divider 6 only) | 0 of 400 |

Of the 58 cases, 50 have the bit clock and frame sync pins high. The other 8 are BUG-009 (divider 1, inverted bit clock, active-low frame sync).

**Causes.** A: the flop with the last frame sync level is updated while the unit is off, with the old source and the old active level. B: the delayed frame sync of a starting master still holds the 0 of its off state, which is the active level of the active-low formats.

**Strategies**

| Rank | Strategy | Coverage | RTL change | Software | Risk |
|---|---|---|---|---|---|
| **1, recommended** | Correct A and B | All measured cases | 5 lines added, 3 deleted in 1 file, no flop (measured on the trial copy) | None | Low: only the start of a unit changes |
| 2 | Correct A only | The slave; the shared clock stays wrong for the active-low formats | 1 line | Hold the pins low for the shared clock | Low, but BUG-013 stays partly open |
| 3 | No RTL change, document it | None | None | Enable a slave only while the master is stopped; hold the pins low for the shared clock | The user of the IP must know the rule |

**Proposed change, strategy 1**

| ID | Place | Change | Why |
|---|---|---|---|
| E1 | `:801`, `reg_ws_lvl_d` | The level counts as active while the unit is off | The first cycle after the configuration load cannot show an edge |
| E2 | `:478`, `reg_ws_pipe` | While a master is in ARM, all stages of the frame sync delay take the inactive level | No old value leaves the delay after the start |
| E3 | `:986`, `o_eff_ws` | While a master is in ARM, the other unit sees the inactive level | The delay itself is one cycle late |

**What changes for a user of the IP**

- Registers, ports, parameters and the software sequence: no change.
- A slave that is enabled inside an active frame sync waits for the next edge. It starts up to one frame later than today, but aligned.
- An edge in the very first master clock cycle after the configuration load is not used; the unit then starts one frame later.
- Loopback and the shared clock no longer lose the first frame of BUG-009. For an external receiver nothing changes, so the waiver ASM-023 stays, limited to external receivers.

**Trial result.** Lint, default build: the same number of messages of every class. Existing tests with one seed: groups C, D, E, H, I, J, L and M ran 1,508 checks and 1 failed. The failing check is TEST-033, inverted bit clock with divider 1. For BUG-009 this test skips the first frame in that setting; with the trial the first frame is received, so its comparison is one frame off. The probe, which compares from the first word, passes in the same setting. Not done on the trial: the other groups, seeds and builds, the timing estimate and the waveforms.

**Budget**: 1 RTL file, no new module, state or flop, at most 15 changed code lines.

**Tests.** They follow the rules R-281 to R-283, R-286, R-310 to R-312 and R-320 to R-322 of the skill `vlsit-verification-generator`. The expected values come from the self-written serial device model `i2s_dev`, which is written from the specification and REF-006 and reads no signal inside the design. A comparison of transmitted and received loopback data alone is not accepted as evidence (R-320).

| Test | Kind | Content | Judge |
|---|---|---|---|
| TEST-050, new | feature | Slave receiver and slave transmitter enabled at 24 places of a running frame: six formats, both clock polarities, also after a change from an active-high to an active-low format. Checks: the first word is the first slot; word order; no sync error; a frame starts only after an edge; no word before the first frame | `i2s_dev` as master, source and capture |
| TEST-051, new | feature | Shared clock in both directions, four pin levels, start gaps of 3 and 60 cycles, and a group start. Checks: received words; transmitted words; frame count; no sync error; no word before the first frame sync | `i2s_dev` as source and capture on the pins of the clock master |
| TEST-033, changed | feature | Loopback with the four pin levels; the exception for BUG-009 is removed | A new small loopback predictor made from the specification: mask, data width and word order. The sent-to-received comparison stays as an extra check |
| TEST-049 | basic | Goes back to its place before TEST-033, so that the order of the tests no longer hides the defect | As today |
| Groups A to M | basic | Complete regression: 3 seeds, synthesis branch, 8 parameter builds, illegal builds, coverage | As today |
| Injected bugs M52 to M54 | - | Remove E1, E2 and E3 one by one. One that is not caught means a missing check or a change that is not needed | TEST-050, TEST-051 |

Each new test gets the header of R-281 with at least five checks, and one waveform. The model is first qualified with known frames and with a wrong frame that it must reject.

New file: `verification/docs/model_register.json`, with every interface of the IP and the model that judges it. `vlsit_model_check.py check` reads it. An interface without an independent model is reported as a gap, not as a pass. A difference that the specification does not decide goes to the user (R-322).

Validation commands: `verificationbuild.sh`, `mutate.py`, `verificationrun_wf.sh`, `verificationillegal.sh`, `vlsit_model_check.py check`, `vlsit_bug_report.py check`, `vlsit_rtl_check.py check`, lint before and after, and the 600 MHz estimate.

Other files: the testbench and the list of injected bugs; the specification (state ARM, REQ-FUNC-018, REQ-FUNC-019, ASM-023, ASM-025, tests and traceability); the verification guide, the coverage report, the bug report and this report.

**Decision in this approval**

| Decision | Proposal |
|---|---|
| BUG-013 | Fix RTL with E1 to E3 |

Do you approve plan version 5, including the RTL file, the behavior, the tests and the validation commands? Reply APPROVE, REVISE, or STOP.

### 8.16 Plan version 6: 600 MHz for the largest build (FIFO)

Status: approved by the user on 2026-12-27 and implemented; results in section 9.7. The numbers of this section are from the trial before the approval, on a copy of the RTL outside the repository.

**Requirement**: FREQ-001, 600 MHz (1,667 ps) on the APB clock also with 4+4 lines, FIFO depth 64 and 3 synchronizer stages.

**Cause.** One APB cycle holds the whole chain: register address, address decode, read event, line selection, empty check, next read pointer, 64:1 word selection of the shared FIFO, output register. The same event also feeds the 10-bit subtraction of the level. An earlier statement of this report, that a correction needs a change of the shared FIFO, was wrong: the chain can be cut inside this IP.

**Trials, estimate before layout, open 45 nm library**

| | Version 1.1 | Trial 2 | Trial 3 | Trial 4 | **Trial 5, proposed** |
|---|---:|---:|---:|---:|---:|
| Largest build, worst APB path | 1,819 ps | 1,647 ps | 1,689 ps | 1,667 ps | **1,532 ps** |
| Largest build, cells in the longest path | 31 | 27 | 28 | 27 | 26 |
| Largest build, APB registers over a limit | 173 | 13 | 12 | 14 | 12 |
| Largest build, flops | 19,857 | 19,892 | 19,892 | - | 19,893 |
| Default build, worst APB path | 1,390 ps | 1,645 ps | 1,514 ps | 1,408 ps | **1,200 ps** |
| Default build, APB registers over a limit | 2 | 3 | 2 | 2 | 1 |
| Function in simulation | Correct | **Wrong** | **Wrong** | **Wrong** | Correct in 28 runs |

- Trial 5 leaves 135 ps, 8 % of the period, in the largest build. It is an estimate; timing after layout is still open (TBD-002, TBD-004).
- The limit of 15 cells is **not** met: 26 cells in the level, 21 in the word selection. The default build does not meet it today either.

**What the wrong trials showed.** They look right and pass most tests, so the plan names the traps:

1. Trial 2 delays the level together with the read. The receive `single` output is then still high after the read of the last word, and a DMA controller could read one word too many. TEST-049 found it.
2. Trial 3 counts the read at once and takes the word one cycle later. When the FIFO is empty at the first moment and a word arrives at the second, count and FIFO disagree for good. TEST-049 found it.
3. Trials 1 to 4 share this cause: the word that arrives in that cycle is taken out although software already got 0. **The word is lost, and no present test checks the data here.** TEST-052 closes this hole.

Trial 5 registers the *accepted* read (the line is read and is not empty), and the DMA and watermark conditions take a pending read into account.

**Simulation of trial 5.** All test groups A to N, one seed, default build and 4 lines with depth 64: 28 runs, 8,657 checks, 0 failed. A temporary check of the word sequence, added outside the repository, found 6 gaps in trial 4 and none in version 1.1 and in trial 5. Not run on the trial: the other seeds and builds, lint, coverage, injected bugs.

**Strategies**

| Rank | Strategy | Result | RTL | Risk |
|---|---|---|---|---|
| **1, recommended** | Cut the chain inside this IP (E1 to E5) | Delay met with 8 % margin; cell limit not met | 3 files of this IP, no new module | Medium: the read path of the receive FIFO changes; the traps above are known and tested |
| 2 | Strategy 1 and an optional pipeline parameter in the shared FIFO, off by default | Expected to meet the cell limit; not measured | Also `001_AsyncGrayFIFO`, used by eight IPs | Regression of the other IPs |
| 3 | No RTL change; specify 540 MHz for the largest build | Safe | None | The target stays open |

**Proposed change, strategy 1**

| ID | File | Change | Why it is allowed |
|---|---|---|---|
| E1 | `m_vlsit_i2s_rxfifo.sv` | Register the accepted read of each line; the word leaves the FIFO one cycle later | Two reads of the data register are at least 3 APB cycles apart, so the empty flag is up to date for the next read |
| E2 | `m_vlsit_i2s_regctl.sv` | Register the line selection of both directions | It changes only after an access |
| E3 | `m_vlsit_i2s_rxfifo.sv`, `m_vlsit_i2s_txfifo.sv` | Register the binary word count of the other clock domain before the multiplication by the lines | The count arrives later, which is the safe side for both levels (DEC-033) |
| E4 | The same files | Calculate both possible levels in parallel and select late | Same function |
| E5 | `m_vlsit_i2s_regctl.sv` | Watermark condition and empty flag include the read that is still pending | Keeps the DMA request and `single` in the same cycle as today |

**What changes for a user of the IP**: nothing in registers, ports, parameters or software sequence. Both levels follow the other clock domain one APB cycle later.

**Budget**: 3 RTL files, no new module, at most 90 changed code lines, at most 40 more flops in the largest build.

**Tests**

| Test | Content |
|---|---|
| TEST-052, new, feature | Default and largest build. Continuous reads of an almost empty FIFO: no word lost, repeated or out of order; reads and writes at the smallest APB distance over all lines; level after every access against a count model; flush, soft reset and a line enable write in the cycle of the delayed read; no DMA request or `single` after the last word |
| TEST-032, TEST-049 | Line order and level, as today |
| Complete regression | 168 runs and the new test, illegal builds, coverage, waveforms |
| Injected bugs, from M55 | Read registered before the empty check (trials 1 to 4); level counted before the word is taken (trial 3); E5 removed (trial 2); E2 with the old line; wrong selection in E4 |

Timing has no fail-before test in simulation. The before and after proof is the estimate of both builds; TEST-052 protects the function.

Validation: `verificationregress.sh`, `mutate.py`, `verificationrun_wf.sh`, `verificationillegal.sh`, lint and `vlsit_rtl_check.py check` before and after, timing estimate of both builds. Documents: DP-003, DEC-033, FREQ-001 and the level latency in the specification, the 600 MHz review and this report.

### 8.17 Plan version 7: tests with models of real I2S devices

Status: approved by the user on 2026-12-27, together with the download of the five files and the installation of GHDL, and implemented; results in section 9.8. The microphone is the Knowles SPH0645LM4H-B, because the datasheet of the ICS-43434 stayed unreadable. The tests are group P; group O is TEST-052.

**Search result, 2026-12-27.** No official Verilog, VHDL or behavioral model of an I2S codec, converter or microphone was found on the pages read. The record is in `devices` of `verification/docs/model_register.json`.

| Source | Result |
|---|---|
| TI product pages (TLV320AIC3104, PCM5102A and others) | IBIS or analog TINA-TI models only, no digital model. A search extract of a TI forum reply says that no such model exists for the TLV320ADC3101 |
| Cirrus Logic and Wolfson, AKM, Analog Devices converters, Infineon, Knowles | Nothing found |
| TDK InvenSense (ICS-43434) | The site refused the request (HTTP 503); not decided |
| Analog Devices HDL library, `axi_i2s_adi` | **Real I2S controller RTL of a manufacturer**, VHDL, GPL-2.0 or ADI BSD; master only, Philips format, both directions |
| Synopsys and Cadence I2S Verification IP | Exists; needs a license and a commercial simulator |
| retroSoC `i2s`, open source | Generic microphone `model/mic.sv` and a controller, Mulan PSL v2; no real part |

**Gap that this plan closes.** The present model `i2s_dev` follows the specification of this IP. It does not know the limits of a real part. Example: the TLV320AIC3104 needs data 6 ns before its sampling edge at 3.3 V and 30 ns at 1.1 V. As a slave transmitter at the smallest clock ratio of 8 and a 100 MHz master clock, this IP has about 9 ns before that edge without pads (estimate from DEC-031). So about 3 ns are left at 3.3 V, and the 1.1 V case fails. No present test shows this.

**Strategies**

| Rank | Strategy | Independence | Needs |
|---|---|---|---|
| **1, recommended** | A and B together. A: `axi_i2s_adi`, unmodified, as external master. B: device models of three real parts from the official datasheets | A: real RTL of another company. B: numbers of the manufacturer | User agreement for the download and for GHDL |
| 2 | B only | Datasheets only | Nothing to install |
| 3 | Vendor kit under NDA, or licensed Verification IP | Highest | Contact or license from the user; can be added later |

A tests only the slave role of this IP, because the ADI controller is always the master. B covers the master role.

**Agreement needed for A**

| Item | Source | Size | License | Place |
|---|---|---|---|---|
| `i2s_controller.vhd`, `i2s_tx.vhd`, `i2s_rx.vhd`, `i2s_clkgen.vhd`, `fifo_synchronizer.vhd` at commit `c4c1fdc` | github.com/analogdevicesinc/hdl, `library/axi_i2s_adi` | 26 KB | GPL-2.0 | Outside the repository; the register keeps the hashes |
| GHDL 4.1.0 (`ghdl-mcode`) | Ubuntu package archive, into WSL | 2.3 MB and dependencies | GPL-2.0-or-later | WSL |

GHDL converts the VHDL to Verilog for Verilator. The conversion is recorded, and the VHDL itself is also run in GHDL with the same stimulus; both must give the same waveform.

**Parts for B**

| Part | Why | Facts read |
|---|---|---|
| TI TLV320AIC3104, codec | I2S, left-justified, DSP and TDM; master and slave; 256 clocks per frame; releases its data line | Datasheet timing tables read, revision G |
| TI PCM5102A, converter | Slave; accepts 32, 48 or 64 clocks per frame (64 or 128 at 384 kHz) and mutes itself when the clock ratio breaks | Datasheet read, revision C |
| TDK ICS-43434, microphone | 24-bit data in 32-clock slots, two parts on one line | **Datasheet not readable yet**; replaced by another microphone if it stays so |

Each model is written from the datasheet only, checks setup, hold, clock width and ratio, and is first qualified with a correct and a wrong frame. It stands beside `i2s_dev`; it does not replace it.

**Tests**

| Test | Role of this IP | Content |
|---|---|---|
| TEST-053 | Master | TLV320AIC3104 as slave: I2S and left-justified, 16, 20, 24 and 32 bits, both directions; half frame of 128 clocks made with 8 slots and a mask |
| TEST-054 | Master | TLV320AIC3104 as slave: DSP and TDM, 256 clocks, second device on the released line |
| TEST-055 | Slave | TLV320AIC3104 as master with the largest output delays; clock ratio sweep to find the real limit at 3.3 V and 1.1 V |
| TEST-056 | Master | PCM5102A: 32, 48 and 64 clocks per frame; underrun with and without automatic restart must not break the clock ratio |
| TEST-057 | Master | Two microphones on one line: channel, 24-bit sign, released line, start-up |
| TEST-058 | Slave | `axi_i2s_adi` as master, both directions, start of the unit inside a running frame, stop and restart |

At least five checks and one waveform for each test (R-281 to R-286). A difference is analyzed first; when the specification does not decide it, the user decides (R-322). New RTL defects get their own plan.

Files: device models and a wrapper in `verification/env/`, tests as group O, the model register, the verification guide and the specification (tests, traceability, slave timing note in section 17). No RTL file.

**Order**: version 6 first, then version 7, so that the device tests run on the final RTL. TEST-053 to TEST-058 also run on version 1.1 once, to separate old defects from new ones.

### 8.18 Plan version 8: a frame sync that comes after the bit clock (BUG-014)

Status: approved by the user on 2026-12-27 ("Duyệt kế hoạch 8") and implemented; the result is in section 9.9. The text below is the plan as it was approved. Its numbers are from a trial on a copy of the RTL outside the repository.

**Requirement**: REQ-FUNC-018. A slave shall start with the frame sync of a clock master that keeps the I2S timing. Section 17.1.2 of the specification and the Philips I2S specification (REF-006) allow a delay of up to 0.8 of the bit clock period; ASM-014, never confirmed, allows one master clock cycle.

**Cause.** `w_start_s` in `rtl/m_vlsit_i2s_frame.sv` takes the frame sync edge only in the cycle of the launch edge or one cycle later. A later edge waits in `reg_ws_pend` for the next launch edge, so the whole stream is one bit late. The words are wrong in both directions until the unit is stopped; the sync error cause is set.

**When it happens.** The delay of the frame sync behind the bit clock, as the IP samples it, is more than one master clock cycle. Measured with the model of the TLV320AIC3104 as clock master, 100 MHz master clock, 200 ns bit clock period, 10 start phases:

| Supply of the codec | Frame sync delay | Wrong starts, present RTL | Wrong starts, trial |
|---|---:|---:|---:|
| 3.3 V | 15 ns | 4 of 10 | 0 of 10 |
| 1.1 V | 50 ns | 10 of 10 | 0 of 10 |

The defect is also in version 1.0 and 1.1. The earlier serial model changes both signals at the same time, so no earlier test could show it.

**Strategies**

| Rank | Strategy | Advantage | Disadvantage |
|---|---|---|---|
| **1, recommended** | Correct the RTL: start at the frame sync edge while the bit clock is at its launch level; hold the edge only when it comes before the launch edge | Works with every I2S master up to half a bit clock period of delay; no change for software | One RTL file; the frame engine is tested again |
| 2 | Keep the RTL and limit the frame sync delay to one master clock cycle in section 7.1 | No RTL change | A common codec works only with a slow master clock or with an extra flop on the board |

**Proposed change, strategy 1**

| ID | Place in `m_vlsit_i2s_frame.sv` | Change |
|---|---|---|
| E1 | `w_start_s` | The condition "launch tick now or one cycle ago" becomes "bit clock at its launch level" |
| E2 | `reg_ws_pend` | Set only when the edge comes while the bit clock is not at its launch level |
| E3 | `reg_tick_l_d` | Removed; not used any more |

Budget: 1 file, at most 12 changed code lines, one flop less for each unit, no new module, no register, port, parameter or software change.

**Remaining limit.** A frame sync that changes later than half a bit clock period, after the sampling edge, is still not accepted at the start, and the running check reports it. This is outside the parts read for plan version 7.

**Trial result**: TEST-053 to TEST-058, seed 1, default build: 329 checks, 0 failed; the present RTL fails the 14 checks of P55-7. Not run on the trial: groups A to O, the other builds and seeds, lint, coverage, injected bugs.

**Tests**: P55-7 of TEST-055 is the fail-before and pass-after test. Added to it: frame sync delays from 0 to 45 % of the bit clock period in all formats and both bit clock polarities, at the smallest legal ratio and with synchronizer depth 3, and a frame sync that comes shortly before the launch edge. Injected bugs: E1 back to the old condition; E2 removed. Then the complete regression, TEST-036, waveforms, coverage, lint, rule check and the timing estimate. Documents: ASM-014, ASM-026, sections 7.1 and 17.1.2, BUG-014, DIS-001.

### 8.19 Plan version 9: independent models for the DMA handshake and for registers, interrupts and level (LNK-06, LNK-07)

Status: proposed and approved by the user on 2026-12-28 ("Duyệt kế hoạch 9") and implemented; results in section 9.10. Verification and documents only; no RTL change.

**Requirement**: rules R-320 and R-321. Every link of the design has a self-written model that calculates the expected behavior from the specification. `verification/docs/model_register.json` names the two links that have none; the model check fails only because of them.

**Gap today**

| Link | What judges it now | What this can miss |
|---|---|---|
| LNK-06, DMA pins | 6 assertions (`DMA-01` to `DMA-06`), TEST-017, TEST-049, TEST-052 | No assertion says when a request or a single *must* rise, or that it matches the FIFO level. This is checked only at the places that the directed tests visit |
| LNK-07, registers, interrupts, level | Expected values written inside each test (`SB-02` to `SB-12`) | A wrong cause, flag, level or register value is seen only when the running test reads that register for that purpose |

**Strategies**

| Rank | Strategy | Advantage | Disadvantage |
|---|---|---|---|
| **1, recommended** | Two predictors beside the design that see only its pins and run in every test: MDL-07 (DMA) and MDL-08 (registers, interrupts, level). MDL-08 calculates the level itself, also for the serial side | Every existing run becomes a check of both links; the level is never copied from the design | Most work; events of the master clock need a time window |
| 2 | The same, but the serial side of the level comes from the level register of the design | About a third less work | A wrong level is not found; does not meet R-321 for the level |
| 3 | Models used only in new directed tests | Smallest | The 192 existing runs gain nothing |

**MDL-08, register, interrupt and level model** (`i2s_reg_model.sv`)

| Part | Expected behavior | Source |
|---|---|---|
| Register table | Offset, field, type and reset value of each register. Generated by a new script from `spec/I2S_CSR.json`, not from the RTL; capability values from the build parameters | REQ-REG-001 to REQ-REG-008, section 11.1 |
| Access | Shadow of each writable field, byte lanes, error cases, unmapped addresses, reserved and `wo` bits read 0. Each completed read is compared | REQ-IF-003 to REQ-IF-008, section 11.4 |
| Causes | Nine causes: set by event or level, write 1 to clear, hardware set wins, injection on the rising edge, masked status, three outputs | REQ-IF-009, REQ-IF-010, REQ-IF-013, section 6.4 |
| Level | Words in and out of both FIFOs, order over lines and slots, full, empty, dropped words, flush, soft reset, line change | REQ-FUNC-012 to 016, 030, 038, INV-001, INV-002 |
| Serial events | Frame starts, slots, frame ends, underrun, overrun, sync, hung and silence, worked out from the bit clock, frame sync and data pins and the shadow configuration | REQ-FUNC-014, 015, 022 to 027, 032, 037, ERR-001 to ERR-005 |

**MDL-07, DMA handshake model** (`i2s_dma_model.sv`, one for each direction)

| Part | Expected behavior | Source |
|---|---|---|
| Request | Three states of the specification; rises when the DMA enable is set and the watermark condition holds, stays until the acknowledge or the disable, returns only after the acknowledge is low and if the condition holds | REQ-FUNC-016, REQ-FUNC-028, section 10.1, OP-012, INV-006 |
| Single | One free word (transmit) or one valid word (receive), low during the acknowledge | REQ-FUNC-029, OP-013 |
| Inputs | Acknowledge pin; level, watermark and enable from MDL-08, never from the design | R-321 |

**Time window for the other clock.** The two clocks are asynchronous, so the cycle in which a serial word reaches the level is not fixed. The model keeps the lowest and the highest level that the specification allows at each moment:

- true for both limits: the output must be active; false for both: it must be inactive; otherwise either value is accepted;
- a serial event is accepted once inside its window, must not come before it, and is a failure when the window ends without it;
- moves on the APB side have no window, they are exact to the cycle (DEC-033);
- each "either value accepted" is counted. The result lists the share for each check; a check that decided in fewer than 5 cases in the whole regression is reported as a gap, not as a pass.

**Independence**

1. A separate agent writes both models. It gets the specification, the register JSON and the pin list, and is told not to open `rtl/`, the injected bugs or the existing tests. The author of this plan has changed the RTL before and so does not write the models. This is an instruction, not a technical barrier; the files that the agent opened are checked afterwards in its log.
2. No RTL file, package, header or internal signal is used; `vlsit_model_check.py` checks the first three, a search for hierarchical references the last.
3. The unclear points below and every point that the agent finds are recorded **before** the first comparison with the design.

**Unclear points found so far in the specification**

| ID | Point | Treatment in the plan |
|---|---|---|
| U1 | Section 7.2 says that serial words reach the level three APB cycles after the crossing; section 10.4 says `PARA_I2S_SYNC_DEPTH` + 1 APB cycles in total | The window covers both. The measured value and a corrected text are shown to the user |
| U2 | REQ-FUNC-029 and the port table do not say whether the single signal needs the DMA enable bit | Not judged while the enable bit is 0; the behavior of the design is shown to the user, who decides |

**Qualification, before the models may judge the design** (new `tb_i2s_model_qual.sv`, run by `verificationqual.sh`)

- known answers calculated by hand from the specification, at least 20 for MDL-08 and 12 for MDL-07;
- a correct stream with random phase of the clocks: no failure;
- at least one wrong stream for each check: the check must fail;
- both ends of each window: accepted at the limit, refused one cycle outside.

**Injected bugs**

| Set | Content | Aim |
|---|---|---|
| Existing, 21 bugs | M03 to M05, M09, M10, M15 to M17, M30, M31, M36, M37, M47 to M49, M55 to M60 | Run again with only the two models judging. Shows what the models find without the old checks |
| New, M63 to M74 | Request lost when the level changes before the acknowledge; request kept after the disable; request without the condition after the acknowledge; single high during the acknowledge; clear wins over set; injection by level; frame source ignored; `frm` missing on one output; wrong capability bit; byte lane ignored; level kept after a line change; flag of the wrong unit | Each must be caught by a model |

M08 stays equivalent as long as the acknowledge follows a request.

**New tests**, group Q, each with at least five checks and one waveform:

| Test | Content |
|---|---|
| TEST-060 | DMA in both directions at the same time: random watermark, burst length, acknowledge delay of 0 to 20 cycles, bursts and singles mixed, disable during a request, clock ratios of TEST-021 |
| TEST-061 | Random register traffic while both units run: all registers, byte lanes, error cases; random enable, injection and clear, also in the cycle in which a cause is set |
| TEST-062 | Underrun, overrun, sync error, hung and silence in random order with flush, soft reset and line change; level, causes and DMA pins followed by the models all the time |

**Use in the present tests.** Both models are connected to `tb_i2s.sv` and stay on in all groups and all builds; a test cannot switch them off. The old checks stay. Expected size of the regression: 192 runs plus 12 for group Q.

**When model and design differ.** The difference gets an ID from DIS-003 on. If the specification is clear, a wrong model is corrected with a new qualification run, and a wrong design gets a bug from BUG-017 on with its own fix plan. If it is not clear, both stay as they are and the user decides (R-322). No RTL is changed under this plan.

**Order**

| Step | Work | Finished when |
|---|---|---|
| 1 | Register table script, model contract, list of unclear points | Table equals `I2S_CSR.xlsx`, read by separate code |
| 2 | MDL-08, then MDL-07, by the separate agent | Both compile without the design |
| 3 | Qualification | All known answers pass, all wrong streams fail |
| 4 | Connection to `tb_i2s.sv`, default build, all groups | Every difference has an analysis |
| 5 | Group Q, injected bugs | M63 to M74 caught; result of the 21 old bugs recorded |
| 6 | Full regression, coverage | No open failure, or the open ones are with the user |
| 7 | Model register, specification (tests and traceability), verification guide, this report | Model check passes for LNK-06 and LNK-07 |

**Files**: new in `verification/env/legacy_tb/`: `i2s_reg_model.sv`, `i2s_dma_model.sv`, `i2s_reg_tab.svh` (generated), `i2s_models.svh` (tests of group Q), `tb_i2s_model_qual.sv`; new in `legacy_tools/`: the table script. Changed: `tb_i2s.sv`, `verificationbuild.sh`, `verificationqual.sh`, `verificationregress.sh`, `verificationmutants.txt`, `mutate.py`, and the documents of step 7. Estimate: 1,000 to 1,400 lines of model and bench code.

**Risks**

| Risk | Handling |
|---|---|
| The windows are so wide that the model accepts errors | Shares are counted and reported; injected bugs M09, M10 and M47 to M49 are one word or one cycle wrong and must be caught by the models |
| Simulation becomes slower | Measured in step 4; above 30 % more time the user is told before the full regression |
| Many differences at first, mostly errors of the model | Each is analyzed on its own; a check is never switched off to get a pass |
| Model and design share an error of the specification or of the workbook | Not found by this plan; it stays a point for the review by an engineer (R-284) |

### 8.20 Plan version 10: zeros after an underrun while a slave stops (BUG-019)

Status: approved by the user on 2026-12-29 and implemented; results in section 9.11.

**Requirement**: REQ-FUNC-014 (zeros in a slot without a word) and REQ-FUNC-015 (no storing after an overrun until a flush), with auto restart off, also in ENUM_ST_STOP.

| Rank | Strategy | Advantage | Disadvantage |
|---|---|---|---|
| **1, recommended** | `m_vlsit_i2s_frame.sv:765`: `reg_skip` is set by `i_err` also in ENUM_ST_STOP | One line, no new flop; the same path as for a master; covers both directions | One more term in front of the flop `reg_skip` (master clock) |
| 2 | A new flag in the transmit serializer that holds the underrun for the slot | The frame engine stays as it is | New flop, transmitter only; the later slots need a second rule |
| 3 | Leave ENUM_ST_STOP at once, as from ENUM_ST_RUN | Ends earlier | Busy falls inside the frame; against REQ-FUNC-027 |

**Not changed**: registers, ports, parameters, software sequence, master behavior, behavior with auto restart.

**Trial on a copy of the RTL** (default build, seed 1): group H with 40 iterations 1 model failure before, 0 after; groups A, G, M, O and Q 0 failed.

| Step | Work |
|---|---|
| 1 | TEST-063 in group O, slave, auto restart off. Transmitter: FIFO memory filled with nonzero words, then too few words, disable before the slot that runs empty, slot masks and slot counts varied; every slot without a word must be zero and the underrun cause set once. Receiver: overrun while it stops, read one word, no later word of the frame is stored. Must fail before the change |
| 2 | The RTL line; TEST-063 passes |
| 3 | Injected bug M75: the change undone, must be caught |
| 4 | Lint against the present RTL, rule check |
| 5 | The full regression of plan version 9 starts again with the corrected RTL, so its results belong to one RTL version |
| 6 | Specification: row ENUM_ST_STOP, TEST-063, traceability; BUG-019 closed with the runs |

Budget: 1 RTL file, at most 3 code lines.

### 8.21 Plan version 11: reviews and estimates that open tools allow, default values for the TBDs

Status: approved by the user on 2026-12-30. No RTL change. A new fault is reported and decided apart.

| Step | Work | Result |
|---|---|---|
| 1 | Default values for TBD-003 to TBD-006 (DEC-036 to DEC-039) in the specification and in `sdc/i2s_clocks.sdc` | Done |
| 2 | CDC review from the RTL, the SDC and the flattened netlist | Done: `review/cdc_2026-12-30/` |
| 3 | RDC review and structural check of the clock and reset control in scan mode | Done: `review/rdc_2026-12-30/` |
| 4 | Synthesis with the open 45 nm library for the corrected RTL: timing, area, power; target of TBD-002 = the measured value plus 10 % | Done: section 9.12 and section 13.3 of the specification |
| 5 | Simulation of the mapped netlist without delays, a set of main tests | Done: section 9.12 |
| 6 | Review package for the engineer (rule R-284) with empty decision columns, after a first look by an independent agent | Done: `review/r284_2026-12-30/`. The review by the engineer is open |

**Left to the project**: commercial CDC and RDC tools, scan insertion and test generation, timing with the real library and after layout, simulation with delays, and the values that replace the defaults.

## 9. Implementation results

Sections 9.1 to 9.4 describe plan versions 1 to 3 (commit `0755517`). Section 9.5 describes plan version 4, section 9.6 plan version 5, section 9.7 plan version 6, section 9.8 plan version 7, section 9.9 plan version 8, section 9.10 plan version 9, section 9.11 plan version 10 and section 9.12 plan version 11.

### 9.1 Traceability and changed files

| Requirement item | Module | `file:line` | Summary of the change |
|---|---|---|---|
| F-01, BUG-001, BUG-008 | `m_vlsit_i2s_frame` | `rtl/m_vlsit_i2s_frame.sv:578` | A frame is admitted or skipped as a whole at its first bit; the engine stays in RUN, so the clocks keep running |
| BUG-003 | `m_vlsit_i2s_txfifo`, `m_vlsit_i2s_rxfifo` | `rtl/m_vlsit_i2s_txfifo.sv:178`, `rtl/m_vlsit_i2s_rxfifo.sv:209` | Thresholds limited to the FIFO depth |
| F-02, BUG-002 | `m_vlsit_i2s_txser` | `rtl/m_vlsit_i2s_txser.sv:126` | Output enable only while the unit owns the line; optional release in the padding |
| F-03 mute | `m_vlsit_i2s_frame`, `m_vlsit_i2s_txser` | `rtl/m_vlsit_i2s_frame.sv:711`, `rtl/m_vlsit_i2s_txser.sv:110` | Taken at the frame boundary; zeros are sent and words are still popped |
| F-03 silence | `m_vlsit_i2s_rxdes` | `rtl/m_vlsit_i2s_rxdes.sv:169` | Counter of silent frames, one pulse per episode |
| F-04 | `m_vlsit_i2s_frame`, `m_vlsit_i2s_rxdes` | `rtl/m_vlsit_i2s_frame.sv:394`, `rtl/m_vlsit_i2s_rxdes.sv:128` | One word per line and frame |
| F-05 | `m_vlsit_i2s_rxdes` | `rtl/m_vlsit_i2s_rxdes.sv:137` | Sign extension of right-aligned samples |
| F-06 | `m_vlsit_i2s_regctl` | `rtl/m_vlsit_i2s_regctl.sv:204` | Line pointer over the enabled lines, capacity, flush after a line write |
| F-07 | `m_vlsit_i2s_rxdes`, `m_vlsit_apb_i2s_top` | `rtl/m_vlsit_i2s_rxdes.sv:229` | Internal data path with the delay of the pin synchronizer; pins released |
| F-08 | `m_vlsit_i2s_frame` | `rtl/m_vlsit_i2s_frame.sv:586` | A unit waits in OFF until the other one is ready |
| F-09 | `m_vlsit_i2s_irq` | `rtl/m_vlsit_i2s_irq.sv:108` | Two more registered outputs, ninth cause |
| Configuration | `m_vlsit_i2s_cfgsync`, `m_vlsit_csr_i2s` | `rtl/m_vlsit_i2s_cfgsync.sv:34`, `rtl/csr/m_vlsit_csr_i2s.sv:103` | Snapshot payload and generated register block of version 1.1 |
| BUG-010 (C1 to C4) | `m_vlsit_i2s_cfgsync` | `rtl/m_vlsit_i2s_cfgsync.sv:173`, `:187`, `:193`, `:229` | A snapshot is sent only to a stopped unit; a new enable waits until then, and the engine sees the enable low while it waits |
| BUG-011 (C5) | `m_vlsit_i2s_frame` | `rtl/m_vlsit_i2s_frame.sv:557`, `:646` | A frame whose frame sync has been sent is completed |
| BUG-012 (D1 to D5) | `m_vlsit_i2s_frame` | `rtl/m_vlsit_i2s_frame.sv:540`, `:583`, `:613`, `:657`, `:668`, `:765` | A master with `auto` = 0 completes the frames whose frame sync it has sent and then enters the error state |
| BUG-004 | `m_vlsit_apb_i2s_top` | `rtl/m_vlsit_apb_i2s_top.sv:179` | An illegal parameter set selects a module that does not exist, the same method as in `007_AXI2APB_Bridge` |
| BUG-005 | - | `rtl/filelist.f` | Three library files added |
| BUG-006 | - | `verification/env/` | Paths and tool names corrected, output folder selectable, feature tests and injected bugs added |
| BUG-007 | - | `spec/VLSIT_APB_I2S_HDS.md` | Recovery from a dead clock documented (step S14) |

Other files: `spec/I2S_CSR.xlsx`, `spec/I2S_CSR.json`, `spec/VLSIT_APB_I2S_HDS.md` (version 0.2), six waveform figures, the FSM and block diagrams, `rtl/csr/CSR_GENERATED.md`, `rtl/csr/debug.json` and `verification/docs/verificationREADME.md`.

### 9.2 Change metrics

| Metric | Value |
|---|---|
| Baseline RTL code lines | 4019 |
| Added code lines | 830, of them 18 by plan version 2 and 14 by plan version 3 |
| Deleted code lines | 116, of them 10 by plan version 2 and 5 by plan version 3 |
| Change percentage | 23.54 % (approved limit 25 %). Plan version 3 alone: 1 file, 14 lines added and 5 deleted, 0.40 % (approved: 25 lines), no flop. Plan version 2 alone: 2 files, 18 lines added and 10 deleted, 0.59 % (approved: 30 lines), 2 flops |
| Changed files | 10 `.sv` files and `rtl/filelist.f` |
| New modules | none |

### 9.3 Checks

| Check | Command | Result | Log |
|---|---|---|---|
| Lint, plan version 3 against plan version 2 | Verilator `-Wall`, default, 4-line and minimum builds | PASS, the number of messages of every class is the same before and after | `logs/p3full/lint.txt` |
| Lint, plan version 2 against commit `91dfab2` | Verilator `-Wall`, default, 4-line and minimum builds | PASS, the number of messages of every class is the same before and after | `logs/p2/lint.txt` |
| Lint, plan version 1 against version 1.0 | Verilator `-Wall`, six builds, compared with version 1.0 | PASS for the default, 4-line and minimum builds, except 9 more `PINCONNECTEMPTY` messages for output pins left open on purpose, as in version 1.0. In the builds without a unit or option, inputs of the absent logic are reported as unused, the same class as in version 1.0 | `logs/lint_*.log` |
| RTL rule check | `vlsit_rtl_check.py check` | FAIL of the tool, no new finding: 7 COM-13 errors of `m_vlsit_i2s_frame.sv` and 4 HIE-02 errors of the top module (a rule that the tool did not report in the run of plan version 2), the same before and after plan version 3; they are outside the approved changes | `logs/p3full/rule_*.txt` |
| Tests, default build, metastability seeds 1, 2, 3 | 13 test groups | PASS, 7874 checks, 0 failed, 0 assertion failures (39 runs) | `logs/p3full/full_*`, group J `logs/p4full/full_J_*` |
| Tests of plan version 3 before and after (group M with TEST-046, 394 checks per run) | default build, 3 seeds | Before: 19 checks fail on every seed, all in TEST-046. After: 0 fail | `logs/p3/run_before3_*`, `logs/p3full/full_M_*` |
| Tests of plan version 2 before and after (group M, 332 checks per run) | default build, 3 seeds | Before: 69, 65 and 69 checks fail, all in TEST-040 and TEST-045. After: 0 fail | `logs/grpM/` |
| Synthesis branch | 13 test groups | PASS, 2424 checks, 0 failed, 0 assertion failures (13 runs) | `logs/p3full/syn_*`, group J `logs/p4full/syn_J_*` |
| Parameter builds | 8 builds, 13 test groups each | PASS, 18193 checks, 0 failed, 0 assertion failures (104 runs) | `logs/p3full/<build>_*`, group J `logs/p4full/<build>_J_*` |
| Tests, baseline RTL (version 1.0), same testbench | 12 test groups | Groups A to H: 1431 checks, 0 failed. Groups I to L: 318 of 588 checks failed, as expected for features that version 1.0 does not have | `logs/run_b3_*` |
| TEST-036 illegal builds | `verificationillegal.sh` | PASS, 12 sets rejected and 6 accepted; version 1.0 accepts all 12 illegal sets | `logs/p3full/illegal.txt` |
| Injected bugs | `mutate.py`, 46 bugs | 45 of 46 caught, among them M39 to M42, each of which removes C1, C3, C4 or C5, and the four new ones M43 to M46, which remove D2, D3 (the announced frame), D4 or D5; M18 (a slave with automatic restart stops at an error inside a frame larger than the FIFO) is caught by TEST-047, 3 of 139 checks of group J fail: since the correction of BUG-012 the changed line acts on slaves only, and TEST-027 checks such a frame for a master only, so M18 was missed by all 13 groups until TEST-047 was added on 2026-12-26. M08 (DMA request raised while acknowledged) is not caught; it is equivalent as long as the DMA controller follows the handshake. The first round also missed M24, M18 in the group chosen for it, and M31: for M24 TEST-027 was extended by an error in the middle of a frame larger than the FIFO, M18 was caught by TEST-027 until the correction of BUG-012, and M31 needs more than one data line and is caught in the `lines2` build | `logs/p3full/M*`, `logs/p4full/M18_J_s1.log` |
| Waveforms | `verificationrun_wf.sh` | PASS, 21 of 21 figures match their simulated window, 0 assertion failures. WF-008 and WF-016 were redrawn, because start and stop moved by a few cycles with plan version 2; plan version 3 changes no figure | `logs/p3full/wf.txt` |
| CSR map | `vlsit_csr_info.py diff` | PASS, 4 registers added, 7 extended, 18 unchanged | - |
| Specification | `vlsit_spec_tool.py check` | 4 findings, all present in version 1.0: a Mermaid diagram, the tie cells of the version fields, sections 13.1 and 13.2 | - |
| CDC, RDC, synthesis, timing | - | NOT RUN (no tool provided) | - |

The logs are in `work/`. All results belong to the delivered RTL, except the row of version 1.0 and the comparisons of plan versions 1 and 2; its hashes are in `logs/p3full/rtl.sha256`. After these runs two comments of `m_vlsit_i2s_frame.sv` were wrapped at 100 characters (rule CMT-05); the code is identical line by line, groups M and J pass again on 3 seeds, and the delivered hashes are in `logs/p3full/rtl_final.sha256`.

Test matrix, checks failed / checks run:

| Build | A | B | C | D | E | F | G | H | I | J | K | L | M |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Version 1.0, default | 0/198 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 71/170 | 75/132 | 80/164 | 92/122 | - |
| Version 1.1, default, 3 seeds | 0/606 | 0/1152 | 0/819 | 0/120 | 0/429 | 0/408 | 0/267 | 0/1106 | 0/510 | 0/417 | 0/492 | 0/366 | 0/1182 |
| Version 1.1, synthesis branch | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/122 | 0/394 |
| Version 1.1, `lines2` | 0/264 | 0/590 | 0/427 | 0/40 | 0/215 | 0/136 | 0/129 | 0/269 | 0/202 | 0/139 | 0/172 | 0/122 | 0/426 |
| Version 1.1, `dual` | 0/472 | 0/1086 | 0/887 | 0/40 | 0/359 | 0/136 | 0/209 | 0/653 | 0/266 | 0/122 | 0/178 | 0/122 | 0/490 |
| Version 1.1, `off` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/31 | 0/0 | 0/86 | 0/394 |
| Version 1.1, `mic` | 0/62 | 0/519 | 0/210 | 0/20 | 0/28 | 0/108 | 0/98 | 0/520 | 0/10 | 0/64 | 0/68 | 0/38 | 0/105 |
| Version 1.1, `min` | 0/83 | 0/189 | 0/60 | 0/26 | 0/20 | 0/102 | 0/75 | 0/124 | 0/8 | 0/66 | 0/158 | 0/40 | 0/106 |
| Version 1.1, `rxonly` | 0/62 | 0/249 | 0/68 | 0/20 | 0/72 | 0/113 | 0/38 | 0/175 | 0/56 | 0/91 | 0/68 | 0/39 | 0/202 |
| Version 1.1, `txonly` | 0/190 | 0/135 | 0/197 | 0/20 | 0/63 | 0/125 | 0/56 | 0/72 | 0/112 | 0/48 | 0/96 | 0/39 | 0/189 |
| Version 1.1, `sync3` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/122 | 0/394 |

Groups A to H: TEST-001 to TEST-023, TEST-RND, FLOW-001 (existing behavior). Groups I to L: TEST-024 to TEST-037, and TEST-047 in group J (added on 2026-12-26 with the approval of the user, after plan version 3; test only, no RTL change; version 1.0 was not run with it). Group M: TEST-040 to TEST-046; version 1.0 was run only with its first form (TEST-040 to TEST-044: 14 of 160 checks failed). On version 1.0 only the feature groups fail.

### 9.4 Remaining risks and completion

1. **Refinement of the approved behavior for frames larger than the FIFO.** The plan said that such a frame starts when the FIFO is full. Applied to every frame, this rule broke steady streams that work in version 1.0: with 32 slots and depth 16, 293 of 325 samples were zero. The implemented rule asks for a full FIFO only when the unit recovers from an error (and in on-demand mode). TEST-027 and injected bug M38 cover it.
2. **BUG-009** is documented as ASM-023 and is not corrected, because it is outside the approved plan. The user decided on 2026-12-23 to keep it as a documented limitation.
3. **Checker limit SER-01 was relaxed.** The testbench now allows a data change up to 35 ns after the launch edge at a clock ratio of 8 (30 ns before), because a synchronizer may take one more cycle. The receiver samples at 40 ns, so 5 ns remain. The RTL was not changed for this. The minimum clock ratio (TBD-001) was decided on 2026-12-26 as DEC-031 of the specification; the limits come from a simulation sweep (`logs/ratio/`).
4. **A frame sync error inside a received frame** can still leave a partial frame in the FIFO, as described in section 8.6.
5. The four added waveforms WF-018 to WF-021 were confirmed by the user on 2026-12-26.
6. Clock domain crossings, synthesis and timing were not checked with a tool. The new crossings use the existing library cells: the event vector grew from 4 to 5 bits, one level synchronizer was added for `mute`, and the snapshot is wider.
7. **Code coverage** of the delivered RTL (all 13 groups, 3 seeds): 99.4 % of the line and branch points (329 of 331) and 80.9 % of the toggle points of the design RTL. The two remaining line points are FSM default branches that cannot be reached. The functional coverage goals COV-001 to COV-007 are not measured, because the testbench has no cover groups. See `verification/docs/verificationREADME.md`.
8. The runs were started with a session script that calls `verificationbuild.sh`, `verificationrun_wf.sh`, `verificationillegal.sh` and `mutate.py` and keeps only a few builds at a time. `verificationregress.sh` was not used for the complete regression; it keeps every build, about 160 MB each, until the target `clean` is used.
9. **BUG-012** was reported as an extra frame sync after an overrun at the frame boundary. The measurement showed that a master with `auto` = 0 cut its last frame at every underrun and overrun; plan version 3 corrects it. The 18th frame sync in that test is legal and now has its frame.
10. **Second unit on the same clock.** The frame sync still stops when a master with `auto` = 0 is in the error state, so a unit that shares its clock stops with it, as before.

Completion: every item of plan versions 1, 2 and 3 is implemented on the branch `feat/i2s-1.1`; nothing is pushed.

### 9.5 Plan version 4: scan control and 600 MHz APB clock (2026-12-26, commit `7edbe6c`)

| Item | File | Change |
|---|---|---|
| Scan control of the resets (REQ-DFT-002) | `rtl/m_vlsit_apb_i2s_top.sv`, `rtl/filelist.f` | New input `i_dft_scan_mode`; both reset synchronizers use `m_vlsit_rst_sync_scan` |
| Level path (DEC-033) | `rtl/m_vlsit_i2s_txfifo.sv`, `rtl/m_vlsit_i2s_rxfifo.sv` | The word count from the master domain and the level are registered; the count plus one is precomputed |
| Constraints | `sdc/i2s_clocks.sdc`, `sdc/i2s_io.sdc` | New |

Change metrics against commit `0755517`: 3 `.sv` files, 100 code lines added and 33 deleted, 2.81 %. No new module in the IP.

| Check | Result | Log |
|---|---|---|
| Tests, default build, seeds 1, 2, 3 | PASS, 8,089 checks, 0 failed, 0 assertion failures (39 runs) | `logs/p5full`, group L `logs/p5l` |
| Synthesis branch | PASS, 2,497 checks, 0 failed, 0 assertion failures (13 runs) | the same |
| Parameter builds, 8 builds | PASS, 18,616 checks, 0 failed, 0 assertion failures (104 runs) | the same |
| TEST-036 illegal builds | PASS, 18 parameter sets, 0 failed | `logs/p5full/illegal.txt` |
| Injected bugs | 50 of 51 caught; M08 is equivalent. The first round missed M47 and M48; TEST-049 was made stronger and now catches both | the same |
| Waveforms | 21 of 21 match after WF-010, WF-016, WF-018 and WF-019 were redrawn; only the rows of the FIFO level changed | `logs/p5full/wf.txt`, `wf_after.txt` |
| Code coverage, design RTL, any instance | Line (with branches) 349 / 351 = 99.4%, toggle 6471 / 7854 = 82.4%; no target is set | `verification/docs/coverage_report_v1_1.md` |
| Lint, three builds | The number of messages of every class is the same before and after | - |
| RTL rule check | 11 errors and 28 warnings, the same before and after | - |
| Constraint files | Load in OpenSTA without an error | - |
| CDC, RDC, scan insertion, signed-off timing | NOT RUN (no tool or target library) | - |

Timing estimate (open 45 nm library, before layout, not a sign-off):

| Build | APB before | APB now | Limit 1,667 ps and 15 cells |
|---|---|---|---|
| Smallest | 1,690 ps | 1,067 ps, 13 cells | Met |
| Default | 2,197 ps | 1,483 ps, 20 cells | Delay met; 2 registers have more than 15 cells |
| Largest | 2,377 ps | 1,814 ps, 32 cells | **Not met**: 174 registers over a limit; the worst path is the read path of the shared FIFO `001_AsyncGrayFIFO` |

The master clock keeps its goal of 100 MHz (worst estimate 6,808 ps).

Test matrix, checks failed / checks run:

| Build | A | B | C | D | E | F | G | H | I | J | K | L | M |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Default, 3 seeds | 0/606 | 0/1152 | 0/819 | 0/120 | 0/429 | 0/408 | 0/267 | 0/1102 | 0/510 | 0/417 | 0/492 | 0/585 | 0/1182 |
| Synthesis branch | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/195 | 0/394 |
| `lines2` | 0/264 | 0/590 | 0/427 | 0/40 | 0/215 | 0/136 | 0/129 | 0/269 | 0/202 | 0/139 | 0/172 | 0/195 | 0/426 |
| `dual` | 0/472 | 0/1086 | 0/887 | 0/40 | 0/359 | 0/136 | 0/209 | 0/653 | 0/266 | 0/122 | 0/178 | 0/195 | 0/490 |
| `off` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/31 | 0/0 | 0/159 | 0/394 |
| `mic` | 0/62 | 0/519 | 0/210 | 0/20 | 0/28 | 0/108 | 0/98 | 0/520 | 0/10 | 0/64 | 0/68 | 0/94 | 0/105 |
| `min` | 0/83 | 0/189 | 0/60 | 0/26 | 0/20 | 0/102 | 0/75 | 0/124 | 0/8 | 0/66 | 0/158 | 0/81 | 0/106 |
| `rxonly` | 0/62 | 0/249 | 0/68 | 0/20 | 0/72 | 0/113 | 0/38 | 0/124 | 0/56 | 0/91 | 0/68 | 0/95 | 0/202 |
| `txonly` | 0/190 | 0/135 | 0/197 | 0/20 | 0/63 | 0/125 | 0/56 | 0/72 | 0/112 | 0/48 | 0/96 | 0/68 | 0/189 |
| `sync3` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/195 | 0/394 |

Remaining points:

1. The largest build does not reach 600 MHz in the estimate. Correction of 2026-12-27: this does not need a change of the shared FIFO; plan version 6 (section 8.16, result in 9.7) cuts the path inside this IP.
2. BUG-013 was found by the new tests. It is also in version 1.1; plan version 5 corrects it: section 9.6.
3. Every instance of the IP must connect `i_dft_scan_mode` (0 without scan).
4. The summary line of the run of group L with seed 2 was lost in the first round; its log was complete and passed, and the group was run again.

### 9.6 Plan version 5: correction of BUG-013 (2026-12-26, commit `7edbe6c`)

| Item | `rtl/m_vlsit_i2s_frame.sv` | Change |
|---|---|---|
| E1 | `reg_ws_lvl_d` in `p_ff_frame` | Active while the unit is in OFF, so a new configuration is not an edge |
| E2 | `reg_ws_pipe` in `p_ff_pipe` | Inactive level in all stages while a master is in ARM |
| E3 | `o_eff_ws` | Inactive level for the other unit while a master is in ARM |

Change metrics against plan version 4: 1 file, 6 code lines added and 3 deleted, 0.19 % (approved: 15 lines). No new flop, state or module; no register or port change.

| Check | Result | Log |
|---|---|---|
| New tests on the old and the new RTL | Default build, seed 1: the old RTL fails 123 of 612 checks of group N (TEST-050, TEST-051) and 59 of 311 checks of group L (all in TEST-033); the corrected RTL fails none. TEST-050 and TEST-051 were also run with synchronizer depth 3: 123 checks fail before, 0 after (seeds 1, 2, 3) | `logs/p7first`, `logs/p7l33`, `logs/p7d3` |
| Tests, default build, seeds 1, 2, 3 | PASS, 10,273 checks, 0 failed, 0 assertion failures (42 runs) | `logs/p7full`; group L: `logs/p7l33` |
| Synthesis branch | PASS, 3,225 checks, 0 failed, 0 assertion failures (14 runs) | the same |
| Parameter builds, 8 builds | PASS, 22,126 checks, 0 failed, 0 assertion failures (112 runs) | the same |
| TEST-036 illegal builds | PASS, 18 parameter sets, 0 failed | `logs/p7full/illegal.txt` |
| Injected bugs | 53 of 54 caught, among them M52 to M54, which remove E1, E2 and E3; M08 is equivalent | `logs/p7full` |
| Qualification of the models | PASS, 12 known answers, 0 failed | `verificationqual.sh` |
| Model register | 2 errors: the DMA handshake, and the interrupts, level and register values, have no separate model. This was so before; it is a gap, not a pass | `verification/docs/model_register.json` |
| Waveforms | 21 of 21 figures match without a change; one new waveform for each of TEST-050 and TEST-051 | `verification/docs/wf_test_050.svg`, `wf_test_051.svg` |
| Code coverage, design RTL, any instance | Line (with branches) 349 / 351 = 99.4%, toggle 6475 / 7854 = 82.4%; no target is set | `verification/docs/coverage_report_v1_1.md` |
| Lint, default, minimum and largest build | The number of messages of every class is the same before and after | `logs/p7lint_*` |
| RTL rule check | 11 errors and 28 warnings, the same before and after | - |
| CDC, RDC, scan insertion, signed-off timing | NOT RUN (no tool or target library) | - |

Timing estimate (open 45 nm library, before layout, not a sign-off). The number of flops is the same as with plan version 4 in all three builds (1,486, 3,148 and 19,857):

| Build | APB, plan version 4 | APB, plan version 5 | Limit 1,667 ps and 15 cells | Master clock, worst |
|---|---|---|---|---|
| Smallest | 1,067 ps, 13 cells | 1,071 ps, 13 cells | Met | 2,758 ps |
| Default | 1,483 ps, 20 cells | 1,390 ps, 20 cells | Delay met; 2 registers have more than 15 cells | 5,482 ps |
| Largest | 1,814 ps, 32 cells | 1,819 ps, 31 cells | **Not met**, as before: 173 registers over a limit; the worst APB paths belong to the FIFO level and the read path of the shared FIFO `001_AsyncGrayFIFO` | 6,945 ps |

The change touches only the master clock domain, whose goal is 100 MHz (10,000 ps). The small differences on the APB side come from the mapping of the whole netlist.

Test matrix, checks failed / checks run:

| Build | A | B | C | D | E | F | G | H | I | J | K | L | M | N |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Default, 3 seeds | 0/606 | 0/1152 | 0/819 | 0/120 | 0/429 | 0/408 | 0/267 | 0/1102 | 0/510 | 0/417 | 0/492 | 0/933 | 0/1182 | 0/1836 |
| Synthesis branch | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/311 | 0/394 | 0/612 |
| `lines2` | 0/264 | 0/590 | 0/427 | 0/40 | 0/215 | 0/136 | 0/129 | 0/269 | 0/202 | 0/139 | 0/172 | 0/311 | 0/426 | 0/612 |
| `dual` | 0/472 | 0/1086 | 0/887 | 0/40 | 0/359 | 0/136 | 0/209 | 0/653 | 0/266 | 0/122 | 0/178 | 0/311 | 0/490 | 0/612 |
| `off` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/31 | 0/0 | 0/159 | 0/394 | 0/612 |
| `mic` | 0/62 | 0/519 | 0/210 | 0/20 | 0/28 | 0/108 | 0/98 | 0/520 | 0/10 | 0/64 | 0/68 | 0/94 | 0/105 | 0/240 |
| `min` | 0/83 | 0/189 | 0/60 | 0/26 | 0/20 | 0/102 | 0/75 | 0/124 | 0/8 | 0/66 | 0/158 | 0/81 | 0/106 | 0/18 |
| `rxonly` | 0/62 | 0/249 | 0/68 | 0/20 | 0/72 | 0/113 | 0/38 | 0/124 | 0/56 | 0/91 | 0/68 | 0/95 | 0/202 | 0/240 |
| `txonly` | 0/190 | 0/135 | 0/197 | 0/20 | 0/63 | 0/125 | 0/56 | 0/72 | 0/112 | 0/48 | 0/96 | 0/68 | 0/189 | 0/216 |
| `sync3` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/311 | 0/394 | 0/612 |

The first complete run had one failed run: build `dual` (4 lines, FIFO depth 64), group L, 3 checks L33-4 of TEST-033 at divider 1. The cause was the test, not the RTL. With auto restart off the transmitter stops when its FIFO is empty, and the receiver then correctly reports the missing frame sync (measured: 30 ns later); the test read the flag up to 100 master clock cycles after the last word and counted this as an error. In the default build the receive FIFO overflows first, which hid the mistake. L33-4 now counts a sync error only while the transmitter has not reported an empty FIFO. All builds, seeds and injected bugs of group L were run again with the corrected test; the other groups do not use it. An RTL copy with a false sync error at the end of each frame fails L33-4 in all 28 settings of both the default and the `dual` build, so the corrected check still works.

Remaining points:

1. **E2 is needed only in a corner**: divider 1, synchronizer depth 3 and a global soft reset inside a frame. The first tests did not show it (M53 was missed); TEST-051 now contains the case.
2. For an external receiver, divider 1 with an inverted bit clock and an active-low frame sync still shows no first edge (BUG-009, ASM-023).
3. The review of the new tests and waveforms by a hardware verification engineer (R-284) is open.

### 9.7 Plan version 6: FIFO paths for 600 MHz (2026-12-27)

| Item | File | Change |
|---|---|---|
| E1 | `m_vlsit_i2s_rxfifo.sv` | `reg_rd_en`: the accepted read, registered after the empty check |
| E2 | `m_vlsit_i2s_regctl.sv` | `reg_tx_line_sel`, `reg_rx_line_sel`: registered line selection |
| E3 | `m_vlsit_i2s_rxfifo.sv`, `m_vlsit_i2s_txfifo.sv` | `reg_pbin`: registered binary count of the other clock domain |
| E4 | The same files | `w_level_keep` and `w_level_pop` or `w_level_push` are calculated in parallel |
| E5 | `m_vlsit_i2s_regctl.sv` | `reg_rx_pop`: the empty flag and the watermark condition include the pending read |

Change metrics against plan version 5: 3 files, 66 code lines added and 17 deleted, 1.73 % (approved: 90 lines). 36 more flops in the largest build (approved: 40), 12 in the default build. No new module; no register, port, parameter or software change. DEC-035 records the decision.

Timing estimate (open 45 nm library, before layout, not a sign-off), worst path of the APB clock, limit 1,667 ps and 15 cells:

| Build | Method | Before | After | Registers over a limit | Limit |
|---|---|---|---|---|---|
| Default | A | 1,291 ps, 16 cells | 1,285 ps, 16 cells | 2 -> 1 | Delay met |
| Largest | A | 1,759 ps, 29 cells | **1,624 ps**, 23 cells | 37 -> 15 | Delay met, 43 ps left |
| Default | B | 1,390 ps, 20 cells | 1,527 ps, 18 cells | 2 -> 1 | Delay met |
| Largest | B | 1,819 ps, 31 cells | **1,705 ps**, 26 cells | 173 -> 11 | **Not met**, 38 ps over |

Method A maps the APB logic with its own clock period; method B, used in sections 9.5 and 9.6, maps the whole design at once, so the 10 ns master clock logic decides how the tool spends its effort. The trial before the approval gave 1,532 ps with method B; the final RTL does not reach this value. The largest build is therefore **at the limit**, and only a synthesis with the project library can decide it. The goal of 15 cells is not met. The master clock stays far below its period of 10,000 ps; its longest path has 93 cells in the default and 100 cells in the largest build (goal 90; before: 92 and 96).

| Check | Result | Log |
|---|---|---|
| Regression, groups A to O, 10 builds | 180 runs, 37,246 checks, 0 failed, 0 assertion failures | `logs/p8full`, group O: `logs/p8b2` |
| TEST-052 on the RTL before plan 6 | 150 checks, 0 failed: the change keeps the function | `logs/p8b3` |
| TEST-036 illegal builds | 18 parameter sets, 0 failed | `logs/p8full/illegal.txt` |
| Injected bugs | 59 of 60 caught, among them M55 to M60 for E1 to E5; M08 is equivalent, as before. M47 and M48 were adapted to the changed lines | `logs/p8full`, `logs/p8b1`, `logs/p8b2` |
| Waveforms | 15 of 21 figures match without a change. WF-009, WF-011, WF-014, WF-016, WF-018 and WF-019 were redrawn: only their FIFO level rows changed, by one APB cycle | `output/wave_p8/wf.txt` |
| Code coverage, design RTL, any instance, groups A to P | line 422 / 424 = 99.5%, toggle 6575 / 7932 = 82.9%; no target is set | `verification/docs/coverage_report_v1_1.md` |
| Lint, default, minimum and largest build | The number of messages of every class is the same before and after | `logs/p8lint_*` |
| RTL rule check | 11 errors and 28 warnings, the same as before | `logs/p8rule_new.txt` |
| CDC, RDC, scan insertion, signed-off timing | NOT RUN (no tool or target library) | - |

After the regression only comments of two RTL files were corrected; the code without comments is identical to the tested code.

**Found in the tests, not in the RTL.** M58 (watermark without the pending read) was not caught at first, because no test let a word arrive in the same cycle as a processor read. TEST-052 has this case now (O52-10). Its first form set the DMA acknowledge exactly at a clock edge, which gave 9 false assertion failures in one build; the time was moved and group O was run again in every build.

### 9.8 Plan version 7: tests with models of real I2S devices (2026-12-27)

| Item | Result |
|---|---|
| Models | `dev_tlv320aic3104.sv` (TI codec), `dev_pcm5102a.sv` (TI converter), `dev_sph0645lm4h.sv` (Knowles microphone), written from the datasheets. They are not models of the manufacturers. No RTL file changed |
| Qualification | 23 known-answer checks for the device models and 12 for the older models, 0 failed; good and wrong patterns |
| `axi_i2s_adi` | Five VHDL files at the registered commit, unmodified, outside the repository; converted with GHDL 4.1.0. VHDL and Verilog give the same outputs in 19,906 clock cycles; the 94 cycles before them differ only in the unknown start value of the receive data |
| Tests | TEST-053 to TEST-058, group P, 12 runs: 2,792 checks, **126 failed, all of them P55-7 of TEST-055 (BUG-014)** |
| The same tests on the RTL before plan 6 | 329 checks, 14 failed, all P55-7: the defect is older than plan 6 |
| Not reached | TEST-053 to TEST-058 do nothing in the build `mic`; only TEST-057 runs in `rxonly` and only TEST-056 in `txonly`, because the other tests need both units |

What works with the models: the codec as slave in I2S, left-justified, DSP and TDM (P53, P54); the converter without a mute at an underrun with automatic restart (P56); two microphones on one line (P57); the ADI controller as clock master with starts and stops at 12 places of a frame (P58).

What the tests showed:

1. **BUG-014, new RTL defect**: a slave starts one bit late when the frame sync comes more than one master clock cycle after the bit clock. It was corrected with plan version 8 (section 9.9).
2. **Set-up time as slave transmitter**, measured at the codec without pads: half period less 31 ns at a 100 MHz master clock. At 3.3 V the codec works from the smallest ratio 8 on; at 1.1 V it needs a half period of 70 ns or more, ratio 14. Section 7.1 of the specification has the example.
3. **Channel order, DIS-002**: the left-justified preset 2 puts the first word in the right channel of the TI parts. Preset 4 with two slots fits them. The IP owner decided on 2026-12-28 to describe this in the specification and the register text; the RTL is not changed (ASM-027).

One test error was corrected: TEST-056 waited 9 frames for the last words, too short for a FIFO of 64 words (10 checks in the build `dual`). The wait now follows the depth; at depth 16 it is the same as before, so only the build `dual` was run again.

Test matrix of plan versions 6 and 7, checks failed / checks run, "-" for no check in the build:

| Build | A | B | C | D | E | F | G | H | I | J | K | L | M | N | O | P |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Default, 3 seeds | 0/606 | 0/1152 | 0/819 | 0/120 | 0/429 | 0/408 | 0/267 | 0/1102 | 0/510 | 0/417 | 0/492 | 0/933 | 0/1182 | 0/1836 | 0/450 | 46/987 |
| Synthesis branch | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/311 | 0/394 | 0/612 | 0/150 | 14/329 |
| `lines2` | 0/264 | 0/590 | 0/427 | 0/40 | 0/215 | 0/136 | 0/129 | 0/269 | 0/202 | 0/139 | 0/172 | 0/311 | 0/426 | 0/612 | 0/150 | 15/329 |
| `dual` | 0/472 | 0/1086 | 0/887 | 0/40 | 0/359 | 0/136 | 0/209 | 0/653 | 0/266 | 0/122 | 0/178 | 0/311 | 0/490 | 0/612 | 0/150 | 15/329 |
| `off` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/31 | - | 0/159 | 0/394 | 0/612 | 0/134 | 14/326 |
| `mic` | 0/62 | 0/519 | 0/210 | 0/20 | 0/28 | 0/108 | 0/98 | 0/520 | 0/10 | 0/64 | 0/68 | 0/94 | 0/105 | 0/240 | 0/146 | - |
| `min` | 0/83 | 0/189 | 0/60 | 0/26 | 0/20 | 0/102 | 0/75 | 0/124 | 0/8 | 0/66 | 0/158 | 0/81 | 0/106 | 0/18 | 0/142 | 8/129 |
| `rxonly` | 0/62 | 0/249 | 0/68 | 0/20 | 0/72 | 0/113 | 0/38 | 0/124 | 0/56 | 0/91 | 0/68 | 0/95 | 0/202 | 0/240 | 0/146 | 0/30 |
| `txonly` | 0/190 | 0/135 | 0/197 | 0/20 | 0/63 | 0/125 | 0/56 | 0/72 | 0/112 | 0/48 | 0/96 | 0/68 | 0/189 | 0/216 | 0/4 | 0/24 |
| `sync3` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/311 | 0/394 | 0/612 | 0/150 | 14/309 |

Remaining points:

1. The timing of the largest build needs a decision. DIS-002 was closed on 2026-12-28 in the documents. BUG-014 was corrected with plan version 8.
2. The DMA handshake (LNK-06) and the interrupts, level and register values (LNK-07) still have no separate model (`verification/docs/model_register.json`).
3. The review of the new tests and waveforms by a hardware verification engineer (R-284) is open.

### 9.9 Plan version 8: a frame sync that comes after the bit clock (2026-12-28)

BUG-014 is corrected in commit `c4a2786`.

| Change | Place in `rtl/m_vlsit_i2s_frame.sv` | Result |
|---|---|---|
| E1 | `w_start_s` | A slave starts at the frame sync edge at any time while the bit clock is at its launch level |
| E2 | `reg_ws_pend` | Set only by an edge that comes while the bit clock is not at its launch level |
| E3 | `reg_tick_l_d` | Removed |

| Item | Result |
|---|---|
| Size | 1 file, 2 code lines added and 5 removed, 0.14 % of the code lines; the budget was 12 lines. One flop less for each unit. No register, port, parameter or module changed |
| Fails before, passes after | P55-7 of TEST-055: 14 checks failed before, 0 after. TEST-059: 79 of 144 failed before, 0 after |
| Regression | 192 runs, 41,658 checks, 0 failed, 0 assertion failures. Before the decision on BUG-015: 41,562 checks, 4 failed, all N51-6 of TEST-051 |
| TEST-036 | 18 parameter sets, 0 failed |
| Injected bugs | 62, of them 61 caught; M08 is equivalent. M61 and M62 undo E1 and E2 and are caught by TEST-059 |
| Coverage | Line 364 / 366 = 99.5 %, toggle 6573 / 7930 = 82.9 %; the two lines are default branches that cannot be reached |
| Waveforms | 21 of 21 figures of the specification match the simulation; `wf_test_055` is new and `wf_test_059` added in `verification/docs` |
| Lint | Default, minimum and largest build: the same number of messages as before |
| RTL rule check | 11 errors and 28 warnings, the same as before |

Deviation from the plan: the sweep of frame sync delays is a separate test, TEST-059, and not a part of TEST-055. TEST-055 runs only in builds with both units; TEST-059 runs in every build.

**Timing estimate before layout** (open-source synthesis with the library of the earlier estimates, not a sign-off). The limit of the APB clock is 1,667 ps and of the master clock 10,000 ps:

| Path | Build | Before | After |
|---|---|---:|---:|
| APB clock, APB part alone | Default | 1,285 ps | 1,364 ps |
| APB clock, APB part alone | Largest | 1,624 ps | 1,645 ps |
| APB clock, whole design | Default | 1,527 ps | 1,487 ps |
| APB clock, whole design | Largest | 1,705 ps | 1,569 ps |
| Master clock | Default | 5,885 ps | 5,323 ps |
| Master clock | Largest | 6,800 ps | 7,095 ps |

The change does not touch the APB logic, so the differences of the APB paths, -136 to +79 ps, are the spread of the tool. The largest build is still at the limit; only a synthesis with the library of the project can decide.

What the tests showed:

1. **BUG-015, older RTL behavior, documented as limitation ASM-028**: after a global soft reset with both units on a shared clock, the slave can report one frame sync error, because the two units can leave the reset one master clock cycle apart. It is in step again one frame later. With seeds 1 to 6 the RTL before and after this plan gives the same result. The IP owner chose on 2026-12-28 to update the document: step S14 has a sequence without this error, checked by N51-9 of TEST-051, and N51-6 accepts only this one case.
2. **A test gap was closed**: the injected bug M53 (BUG-013, E2) was not caught in the first round. It shifts the start by one bit, and TEST-051 looked only at the sync error cause. N51-8 now compares the words after the soft reset. So E2 of BUG-013 is still needed.
3. **Limit of the running check**: a frame sync that is late by exactly one bit clock from the first frame on is not reported (ASM-014).
4. **First bit of a slave transmitter**: in the formats without an early frame sync the first bit can be wrong when the frame sync comes late, because the transmitter cannot send before it has seen the frame sync. Section 7.1 of the specification has the condition.

Test matrix, checks failed / checks run, "-" for no check in the build:

| Build | A | B | C | D | E | F | G | H | I | J | K | L | M | N | O | P |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Default, 3 seeds | 0/606 | 0/1152 | 0/819 | 0/120 | 0/429 | 0/408 | 0/267 | 0/1102 | 0/510 | 0/417 | 0/492 | 0/933 | 0/1182 | 0/2340 | 0/450 | 0/987 |
| Synthesis branch | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/311 | 0/394 | 0/780 | 0/150 | 0/329 |
| `lines2` | 0/264 | 0/590 | 0/427 | 0/40 | 0/215 | 0/136 | 0/129 | 0/269 | 0/202 | 0/139 | 0/172 | 0/311 | 0/426 | 0/780 | 0/150 | 0/329 |
| `dual` | 0/472 | 0/1086 | 0/887 | 0/40 | 0/359 | 0/136 | 0/209 | 0/653 | 0/266 | 0/122 | 0/178 | 0/311 | 0/490 | 0/780 | 0/150 | 0/329 |
| `off` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/31 | - | 0/159 | 0/394 | 0/768 | 0/134 | 0/326 |
| `mic` | 0/62 | 0/519 | 0/210 | 0/20 | 0/28 | 0/108 | 0/98 | 0/520 | 0/10 | 0/64 | 0/68 | 0/94 | 0/105 | 0/312 | 0/146 | - |
| `min` | 0/83 | 0/189 | 0/60 | 0/26 | 0/20 | 0/102 | 0/75 | 0/124 | 0/8 | 0/66 | 0/158 | 0/81 | 0/106 | 0/42 | 0/142 | 0/129 |
| `rxonly` | 0/62 | 0/249 | 0/68 | 0/20 | 0/72 | 0/113 | 0/38 | 0/124 | 0/56 | 0/91 | 0/68 | 0/95 | 0/202 | 0/312 | 0/146 | 0/30 |
| `txonly` | 0/190 | 0/135 | 0/197 | 0/20 | 0/63 | 0/125 | 0/56 | 0/72 | 0/112 | 0/48 | 0/96 | 0/68 | 0/189 | 0/336 | 0/4 | 0/24 |
| `sync3` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/311 | 0/394 | 0/780 | 0/150 | 0/309 |

Not run: CDC and RDC tools, scan insertion, synthesis and timing with the library of the project, gate-level simulation. The review of the tests and waveforms by a hardware verification engineer (R-284) is open.

### 9.10 Plan version 9: independent models for the DMA handshake, registers, interrupts and level (2026-12-30)

| Item | Result |
|---|---|
| Models | MDL-08 (`i2s_reg_model.sv`, 18 checks) and MDL-07 (`i2s_dma_model.sv`, 10 checks), written from the specification by an agent without access to the RTL or the testbench. The register table comes from `spec/I2S_CSR.json` |
| Qualification without the design | 170 checks, 0 failed: known answers calculated by hand, wrong streams that must fail, both ends of each window, random streams |
| Use | Both models judge every test of every build; a test cannot switch them off |
| Wrong decisions on the design | 0 in 204 runs |
| Injected bugs | 75 different bugs: 74 caught, 65 of them by the two models. M68 (frame source ignored) and M71 (wrong capability bit) are caught by a model only. M08 is equivalent |
| Not caught by the models | M08, M15, M23, M24, M32, M41, M45, M46, M51, M53; except for M08 the checks of the tests catch them |

Differences between model and design:

| ID | Subject | Result |
|---|---|---|
| DIS-003, DIS-004 | Unclear text of the specification | Specification corrected, decision of the user |
| DIS-005 | Old FIFO data after an underrun in a slave that stops | BUG-019, corrected with plan version 10 |
| DIS-006, DIS-007 | Single transfers and the request; the decision instant of a receiver with auto restart | BUG-020 and BUG-021, specification clarified, decision of the user |

Limits of the models: DM-02 accepts both values in 99 % and DM-06 in 94 % of the cycles, because the level that the design sees is known only within a window. No injected bug was caught by DM-02; its ability to fail is shown only by the wrong streams of the qualification. A request that does not rise is also covered by the checks of the DMA tests. RM-05 accepts both values in 57 %.

Correction of an earlier count: the first complete run counted 78 of 79 mutant runs as caught. Four of the 79 runs repeat a bug in a build with 4 lines and depth 64. One of them, M59, was counted because a check of MDL-07 failed on the receive side, which the bug does not touch. That check was wrong and was corrected. M59 itself is caught in the default build by TEST-049 and by MDL-07; the large build with group O does not show it, as in plan version 8.

### 9.11 Plan version 10: zeros after an underrun while a slave stops (2026-12-30)

BUG-019 is corrected in `rtl/m_vlsit_i2s_frame.sv`: `reg_skip` is set by an error also in ENUM_ST_STOP.

| Item | Result |
|---|---|
| Size | 1 file, 2 code lines instead of 1, and a comment. No flop, register, port, parameter or module changed |
| Fails before, passes after | TEST-063: 11 of 110 checks failed before, 0 after |
| Regression | 204 runs, 44,751 checks, 0 failed, 0 assertion failures, 0 wrong decisions of the models |
| TEST-036 | 18 parameter sets, 0 failed |
| Injected bug | M75 undoes the change and is caught |
| Coverage | Line 364 / 366 = 99.5 %, toggle 6829 / 7930 = 86.1 %; the uncovered lines are `m_vlsit_i2s_dmahs.sv:70` and `m_vlsit_i2s_frame.sv:685`, default branches that cannot be reached |
| Lint and RTL rule check | The same number of messages as before |

TEST-064 and M76 belong to the reset review of plan version 11 and are not part of this table. They ran apart in all ten builds: 6,687 checks, 0 failed; M76 is caught.

Test matrix, checks failed / checks run, "-" for no check in the build:

| Build | A | B | C | D | E | F | G | H | I | J | K | L | M | N | O | P | Q |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Default, 3 seeds | 0/606 | 0/1152 | 0/819 | 0/120 | 0/429 | 0/408 | 0/267 | 0/1102 | 0/510 | 0/417 | 0/492 | 0/936 | 0/1182 | 0/2340 | 0/780 | 0/987 | 0/589 |
| Synthesis branch | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/312 | 0/394 | 0/780 | 0/260 | 0/329 | 0/184 |
| `lines2` | 0/264 | 0/590 | 0/427 | 0/40 | 0/215 | 0/136 | 0/129 | 0/269 | 0/202 | 0/139 | 0/172 | 0/312 | 0/426 | 0/780 | 0/260 | 0/329 | 0/207 |
| `dual` | 0/472 | 0/1086 | 0/887 | 0/40 | 0/359 | 0/136 | 0/209 | 0/653 | 0/266 | 0/122 | 0/178 | 0/312 | 0/490 | 0/780 | 0/260 | 0/329 | 0/205 |
| `off` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/31 | - | 0/160 | 0/394 | 0/768 | 0/244 | 0/326 | 0/192 |
| `mic` | 0/62 | 0/519 | 0/210 | 0/20 | 0/28 | 0/108 | 0/98 | 0/520 | 0/10 | 0/64 | 0/68 | 0/95 | 0/105 | 0/312 | 0/171 | - | 0/128 |
| `min` | 0/83 | 0/189 | 0/60 | 0/26 | 0/20 | 0/102 | 0/75 | 0/124 | 0/8 | 0/66 | 0/158 | 0/82 | 0/106 | 0/42 | 0/162 | 0/129 | 0/126 |
| `rxonly` | 0/62 | 0/249 | 0/68 | 0/20 | 0/72 | 0/113 | 0/38 | 0/124 | 0/56 | 0/91 | 0/68 | 0/96 | 0/202 | 0/312 | 0/196 | 0/30 | 0/130 |
| `txonly` | 0/190 | 0/135 | 0/197 | 0/20 | 0/63 | 0/125 | 0/56 | 0/72 | 0/112 | 0/48 | 0/96 | 0/68 | 0/189 | 0/336 | 0/64 | 0/24 | 0/92 |
| `sync3` | 0/202 | 0/384 | 0/273 | 0/40 | 0/143 | 0/136 | 0/89 | 0/168 | 0/170 | 0/139 | 0/164 | 0/312 | 0/394 | 0/780 | 0/260 | 0/309 | 0/194 |

### 9.12 Plan version 11: reviews and estimates with open tools (2026-12-30)

No RTL change. The netlist is the RTL with the correction of BUG-019, mapped to the open 45 nm library.

**Timing, area and power.** The values are in section 13.3 of the specification. All four builds meet 600 MHz with the margin of 10 % in OpenSTA; with the more careful estimate the largest build and CFG-MIC meet the period but not the margin. When the whole design is mapped at once, the slack of the APB clock after the margin is 0.303 ns in the default and 0.106 ns in the largest build.

The reset trees are not built, so recovery and the load of the reset nets are not checked.

The first OpenSTA run showed -1.448 ns for the largest build. The netlist of the mapper has no buffers behind the flops, so one flop drove a net with very many loads. The values above are from the same netlist with buffer trees, as a layout tool builds them.

**Simulation of the netlist** (default build, no delays, random start values, the testbench is unchanged; a thin wrapper gives it the internal names):

| Run | Result |
|---|---|
| Groups A, B, C, G, H, L, M, N, O and Q | PASS, 3,578 checks, 0 failed, 0 assertion failures, 0 wrong decisions of the models |
| Group J | PASS, 139 checks, 0 failed |
| Wrong gate: bit counter of the transmit frame engine | Group B: caught; 72 of 384 checks, 3 assertions and 10 model decisions failed |
| Wrong gate: bit 10 of the transmit shift register | Group B: caught; 6 of 384 checks, 0 assertions and 5 model decisions failed |
| Wrong gate: level of the receive FIFO | Group O: caught; 113 of 865 checks, 0 assertions and 25 model decisions failed |
| Wrong gate: output enable in the padding of a slot | Group J: caught; 4 of 139 checks, 0 assertions and 5 model decisions failed |
| Four-state simulation, 48 kHz stereo, APB clock 600 MHz and 100 MHz | 32 received words correct at each clock, no unknown output |

The gate on the output enable was not caught by group B, which does not use the tri-state padding; group J has the tests for it. Two faults of the bench were found and corrected on the way: the cell model of the flop reset only on an edge and not on the level, and the software of the four-state run wrote 8 words into a FIFO with 11 of 16 words. The second one shows a point for drivers: when the interrupt is enabled before the first fill, the old watermark cause stays set. Clear it after the fill, or read the level before each refill.

The 21 figures of section 10.3 of the specification were compared again with the corrected RTL: 21 match.

Not run on the netlist: groups D, E, F, I, K and P, other builds, delays, scan.

**Review package (R-284).** `review/r284_2026-12-30/` has all 63 tests, the ten tests with the highest risk with waveforms, and 14 points for the engineer. An independent AI agent looked at the ten tests first, as advice only: 5 agree, 3 need information, 2 disagree (TEST-061, TEST-062). The reasons are gaps of the tests, not faults of the design. They are not corrected in this plan.

**CDC and RDC.** The findings of both reviews were confirmed by Nguyen Quan on 2026-12-30.

**Open**: the review of tests and waveforms by the engineer (R-284); a test for REQ-PERF-001; the gaps P-7 to P-13 of the package; and the items of section 8.21 that are left to the project.
