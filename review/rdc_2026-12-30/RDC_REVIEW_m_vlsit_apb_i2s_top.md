# RDC review of m_vlsit_apb_i2s_top

Reset-domain crossing (RDC) review of the I2S controller, version 1.1 with the correction of BUG-019, 2026-12-30. No commercial RDC tool was
available. The engineer confirmed the findings on 2026-12-30. This confirms the review and is not a tapeout sign-off.

## 1. Summary

| Item | Value |
|---|---|
| Design | `m_vlsit_apb_i2s_top` (022_APB_I2S) |
| RTL | `rtl/filelist.f`, 24 files, SHA-256 in the input table |
| SDC | `sdc/i2s_clocks.sdc`, `sdc/i2s_io.sdc` |
| Tool report | none, 0 violations |
| Waiver | absent |
| Reset domains | 2 |
| Crossings | 24 (pulse 3, level 21) |
| Mechanisms | 3 used, 0 claimed |
| Violations | 0 total, 0 active, 0 waived |
| Groups | 2 |
| Verdicts | fix RTL 0, fix SDC 0, waive 1, not RDC 1 |
| Gate | `RESULT: PASS, 2 finding(s)` |
| Check | `vlsit_rdc_check.py`: `RESULT: PASS (0 error(s), 0 warning(s), 9 section(s), 3 figure(s), 2 group(s), engineer confirmed 0, pending 2)` |

## 2. Inputs

| Input | Path | SHA-256 | Present |
|---|---|---|---|
| RTL | `000_Common/rtl_lib/m_vlsit_afifo_cell_sync.sv` | `0b67e3682c6e79b7` | yes |
| RTL | `000_Common/rtl_lib/m_vlsit_rst_sync.sv` | `04b8cecad5d0be66` | yes |
| RTL | `000_Common/rtl_lib/m_vlsit_rst_sync_scan.sv` | `6c4b1c8a3a66071d` | yes |
| RTL | `000_Common/rtl_lib/m_vlsit_event_sync.sv` | `99f5386cc616cfb9` | yes |
| RTL | `rtl/csr/m_vlsit_csr_sync.sv` | `2a21287d66bc122e` | yes |
| RTL | `rtl/csr/m_vlsit_csr_i2s.sv` | `b2ce4f547c0186e0` | yes |
| RTL | `010_Async4PhaseHandshake/rtl/m_vlsit_ahs4_dst.sv` | `4430659bdab7badc` | yes |
| RTL | `010_Async4PhaseHandshake/rtl/m_vlsit_ahs4_src.sv` | `4999182ac46253ee` | yes |
| RTL | `010_Async4PhaseHandshake/rtl/m_vlsit_ahs4_top.sv` | `357504488706fe7b` | yes |
| RTL | `rtl/m_vlsit_i2s_cfgsync.sv` | `17df92eac29927f3` | yes |
| RTL | `rtl/m_vlsit_i2s_dmahs.sv` | `52253e2b6bfb6792` | yes |
| RTL | `rtl/m_vlsit_i2s_frame.sv` | `81f49a89a1a23421` | yes |
| RTL | `rtl/m_vlsit_i2s_irq.sv` | `09233c73bdc692e1` | yes |
| RTL | `rtl/m_vlsit_i2s_regctl.sv` | `13ce0663a00ba97a` | yes |
| RTL | `rtl/m_vlsit_i2s_rxdes.sv` | `9f5dbfd7a52f818b` | yes |
| RTL | `001_AsyncGrayFIFO/rtl/m_vlsit_afifo_sync.sv` | `0c9cad2fe8a16c1a` | yes |
| RTL | `001_AsyncGrayFIFO/rtl/m_vlsit_afifo_mem.sv` | `619bf75e6950339d` | yes |
| RTL | `001_AsyncGrayFIFO/rtl/m_vlsit_afifo_rd.sv` | `4fa36f8b42d2d57f` | yes |
| RTL | `001_AsyncGrayFIFO/rtl/m_vlsit_afifo_wr.sv` | `873d3c08ea8db7e8` | yes |
| RTL | `001_AsyncGrayFIFO/rtl/m_vlsit_afifo_top.sv` | `96172af9f4091bb6` | yes |
| RTL | `rtl/m_vlsit_i2s_rxfifo.sv` | `8b4e85ddcc552754` | yes |
| RTL | `rtl/m_vlsit_i2s_txfifo.sv` | `d794263b13e13d70` | yes |
| RTL | `rtl/m_vlsit_i2s_txser.sv` | `02a6482e3b94f843` | yes |
| RTL | `rtl/m_vlsit_apb_i2s_top.sv` | `8d9d4487dd7c80b8` | yes |
| SDC | `sdc/i2s_clocks.sdc` | `04b0017a70b0c3ef` | yes |
| SDC | `sdc/i2s_io.sdc` | `603312ebe7a36b11` | yes |
| Specification | `spec/VLSIT_APB_I2S_HDS.md` | `e37eed2162232605` | yes |
| Tool report | - | - | no |
| Waiver | - | - | no |

SHA-256 of the file with LF line ends, first 16 hex digits. The review changed none of the files.

## 3. Reset domains

Flop bits of the flattened netlist of the default build with a FIFO depth of 4.

| Domain | Reset signal | Assertion | Flops | Clock | Source (file:line) | SDC constraint |
|---|---|---|---|---|---|---|
| RST-APB | `i_rst_n_apb` through `u_rstsync_apb` | asynchronous, release synchronous | 975, and 2 in the synchronizer | `i_clk_apb` | m_vlsit_apb_i2s_top.sv:344 | i2s_io.sdc:30 |
| RST-MCLK | `i_rst_n_mclk` through `u_rstsync_mclk` | asynchronous, release synchronous | 875, and 2 in the synchronizer | `i_clk_mclk` | m_vlsit_apb_i2s_top.sv:353 | i2s_io.sdc:30 |

160 APB flops and 302 master clock flops have no reset (G-02). No reset is made by logic: the only gate on a reset net is the scan
multiplexer of the library cell. The two reset domains have the same limits as the two clock domains, so every clock crossing is also
a reset crossing.

### 3.1 Clock and reset control in scan mode

The same netlist with `i_dft_scan_mode` = 1, default build and build with 4 + 4 lines and 3 stages:

| Check | Result |
|---|---|
| Flop clocks that come directly from a clock pin | all: 2316 of 2316 and 4105 of 4105 |
| Resets that follow a reset pin without a flop in the path | all flops with a reset |
| Latches, falling-edge flops | 0 |
| Flops that cannot be put in a scan chain | none by structure; the synchronizer cells need their scan version (TBD-005) |

This confirms REQ-DFT-001 and REQ-DFT-002 by structure. Scan insertion and test generation were not run.

## 4. Reset domain crossings

| Id | Signal | From (flop, domain) | To (flop, domain) | Function | Pulse or level | Relationship | Mechanism | Evidence | Group |
|---|---|---|---|---|---|---|---|---|---|
| R-01 | transmit FIFO data, per line | `reg_mem` m_vlsit_afifo_mem.sv:56, RST-APB | `reg_rd_data` m_vlsit_afifo_mem.sv:63, RST-MCLK | sample words to the serializer; read only when the synchronized pointer shows the word | level (bundle) | asynchronous | crossing_flop | m_vlsit_i2s_txfifo.sv:248, i2s_clocks.sdc:38 | G-01 |
| R-02 | transmit FIFO write pointer (Gray) | `reg_wgray` m_vlsit_afifo_wr.sv:156, RST-APB | `u_sync_wr_gray` m_vlsit_afifo_rd.sv:216, RST-MCLK | empty decision | level (Gray) | asynchronous | crossing_flop | m_vlsit_i2s_txfifo.sv:248, i2s_clocks.sdc:38 | G-01 |
| R-03 | transmit FIFO read pointer (Gray) | `reg_rbin` MSB and Gray flops of m_vlsit_afifo_rd.sv, RST-MCLK | `u_sync_rd_gray` m_vlsit_afifo_wr.sv:240, RST-APB | full decision | level (Gray) | asynchronous | crossing_flop | m_vlsit_i2s_txfifo.sv:248, i2s_clocks.sdc:39 | G-01 |
| R-04 | receive FIFO data, per line | `reg_mem` m_vlsit_afifo_mem.sv:56, RST-MCLK | `reg_rd_data` m_vlsit_afifo_mem.sv:63, RST-APB | received words to the processor or DMA | level (bundle) | asynchronous | crossing_flop | m_vlsit_i2s_rxfifo.sv:290, i2s_clocks.sdc:39 | G-01 |
| R-05 | receive FIFO write pointer (Gray) | `reg_wgray` m_vlsit_afifo_wr.sv:156, RST-MCLK | `u_sync_wr_gray` m_vlsit_afifo_rd.sv:216, RST-APB | empty decision | level (Gray) | asynchronous | crossing_flop | m_vlsit_i2s_rxfifo.sv:290, i2s_clocks.sdc:39 | G-01 |
| R-06 | receive FIFO read pointer (Gray) | `reg_rbin` MSB and Gray flops of m_vlsit_afifo_rd.sv, RST-APB | `u_sync_rd_gray` m_vlsit_afifo_wr.sv:240, RST-MCLK | full decision | level (Gray) | asynchronous | crossing_flop | m_vlsit_i2s_rxfifo.sv:290, i2s_clocks.sdc:38 | G-01 |
| R-07 | software-reset request of each FIFO | `reg_req_wr` m_vlsit_afifo_wr.sv:223, write side | `u_sync_req` m_vlsit_afifo_rd.sv:228, read side | pointer clear, first half of a four-phase handshake | level | asynchronous | crossing_flop | m_vlsit_afifo_rd.sv:228, i2s_clocks.sdc:38 | G-01 |
| R-08 | software-reset acknowledge of each FIFO | `o_ack_rd` m_vlsit_afifo_rd.sv, read side | `u_sync_ack` m_vlsit_afifo_wr.sv:252, write side | pointer clear, second half | level | asynchronous | crossing_flop | m_vlsit_afifo_wr.sv:252, i2s_clocks.sdc:38 | G-01 |
| R-09 | word count of each unit (Gray) | `reg_pgray` m_vlsit_i2s_txfifo.sv:219 and m_vlsit_i2s_rxfifo.sv:142, RST-MCLK | `u_sync_pgray` m_vlsit_i2s_txfifo.sv:227 and m_vlsit_i2s_rxfifo.sv:150, RST-APB | level field, watermark, DMA level | level (Gray) | asynchronous | crossing_flop | m_vlsit_i2s_txfifo.sv:227, i2s_clocks.sdc:39 | G-01 |
| R-10 | receive flush done | `reg_req_tgl` m_vlsit_event_sync.sv:80, RST-MCLK | `u_event_done` m_vlsit_i2s_rxfifo.sv:271, RST-APB | clears the flush and reset request bits | pulse (toggle) | asynchronous | crossing_flop | m_vlsit_i2s_rxfifo.sv:271, i2s_clocks.sdc:39 | G-01 |
| R-11 | configuration snapshot, 122 bits plus one per line | `reg_data` m_vlsit_ahs4_src.sv:77, RST-APB | `reg_data` m_vlsit_ahs4_dst.sv:90, RST-MCLK | whole configuration of a unit at its enable | level (bundle) | asynchronous | none | m_vlsit_i2s_cfgsync.sv:218, i2s_clocks.sdc:38 | G-01 |
| R-12 | snapshot request | request flop of m_vlsit_ahs4_src.sv, RST-APB | `u_sync_req` m_vlsit_ahs4_dst.sv:140, RST-MCLK | qualifies X-11 | level | asynchronous | crossing_flop | m_vlsit_ahs4_dst.sv:140, i2s_clocks.sdc:38 | G-01 |
| R-13 | snapshot acknowledge | `reg_ack` m_vlsit_ahs4_dst.sv:100, RST-MCLK | `u_sync_ack` m_vlsit_ahs4_src.sv:99, RST-APB | ends the handshake | level | asynchronous | crossing_flop | m_vlsit_ahs4_src.sv:99, i2s_clocks.sdc:39 | G-01 |
| R-14 | slot mask, 32 bits | `reg_data` m_vlsit_ahs4_src.sv:77, RST-APB | `reg_data` m_vlsit_ahs4_dst.sv:90, RST-MCLK | slot mask taken at a frame boundary | level (bundle) | asynchronous | none | m_vlsit_i2s_cfgsync.sv:279, i2s_clocks.sdc:38 | G-01 |
| R-15 | slot mask request | request flop of m_vlsit_ahs4_src.sv, RST-APB | `u_sync_req` m_vlsit_ahs4_dst.sv:140, RST-MCLK | qualifies X-14 | level | asynchronous | crossing_flop | m_vlsit_ahs4_dst.sv:140, i2s_clocks.sdc:38 | G-01 |
| R-16 | slot mask acknowledge | `reg_ack` m_vlsit_ahs4_dst.sv:100, RST-MCLK | `u_sync_ack` m_vlsit_ahs4_src.sv:99, RST-APB | ends the handshake | level | asynchronous | crossing_flop | m_vlsit_ahs4_src.sv:99, i2s_clocks.sdc:39 | G-01 |
| R-17 | enable request of each unit | `reg_en_req` m_vlsit_i2s_cfgsync.sv:197, RST-APB | `u_sync_en` m_vlsit_i2s_cfgsync.sv:313, RST-MCLK | unit enable | level | asynchronous | crossing_flop | m_vlsit_i2s_cfgsync.sv:313, i2s_clocks.sdc:38 | G-01 |
| R-18 | mute | `reg_i2s_tx_ctrl_mute` m_vlsit_csr_i2s.sv:1224, RST-APB | `u_sync_mute` m_vlsit_i2s_cfgsync.sv:325, RST-MCLK | mute, taken at a frame boundary | level | asynchronous | crossing_flop | m_vlsit_i2s_cfgsync.sv:325, i2s_clocks.sdc:38 | G-01 |
| R-19 | busy of each unit | `reg_busy` m_vlsit_i2s_frame.sv:980, RST-MCLK | `u_sync_busy` m_vlsit_i2s_cfgsync.sv:336, RST-APB | status and snapshot launch control | level | asynchronous | crossing_flop | m_vlsit_i2s_cfgsync.sv:336, i2s_clocks.sdc:39 | G-01 |
| R-20 | flush and soft reset requests | `reg_req_tgl` m_vlsit_event_sync.sv:80, RST-APB | `u_event_req` m_vlsit_i2s_cfgsync.sv:349, RST-MCLK | two event bits per unit, acknowledge toggle back | pulse (toggle) | asynchronous | crossing_flop | m_vlsit_i2s_cfgsync.sv:349, i2s_clocks.sdc:38 | G-01 |
| R-21 | unit events (underrun or overrun, sync, hung, frame, silence) | `reg_req_tgl` m_vlsit_event_sync.sv:80, RST-MCLK | `u_event_unit` m_vlsit_i2s_cfgsync.sv:367, RST-APB | interrupt causes and sticky flags, acknowledge toggle back | pulse (toggle) | asynchronous | crossing_flop | m_vlsit_i2s_cfgsync.sv:367, i2s_clocks.sdc:39 | G-01 |
| R-22 | `i_rst_n_apb` | pin | `u_rstsync_apb` m_vlsit_apb_i2s_top.sv:346, RST-APB | reset of all APB flops with a reset | level | asynchronous | async_assert_sync_deassert | m_vlsit_apb_i2s_top.sv:344, i2s_io.sdc:30 | - |
| R-23 | `i_rst_n_mclk` | pin | `u_rstsync_mclk` m_vlsit_apb_i2s_top.sv:355, RST-MCLK | reset of all master clock flops with a reset | level | asynchronous | async_assert_sync_deassert | m_vlsit_apb_i2s_top.sv:353, i2s_io.sdc:30 | - |
| R-24 | write enables and controls of the storage flops | flops with a reset, for example m_vlsit_i2s_rxdes.sv:263, RST-APB and RST-MCLK | `reg_mem`, `reg_rd_data` m_vlsit_afifo_mem.sv:56, `reg_sh`, `reg_word`, `reg_wr_word`, `reg_half` m_vlsit_i2s_rxdes.sv:267, no reset | sample data only | level | same reset or no reset | crossing_flop | m_vlsit_afifo_mem.sv:56, m_vlsit_i2s_txser.sv:158, i2s_clocks.sdc:30 | G-02 |

## 5. Reset mechanisms

### 5.1 `async_assert_sync_deassert`

- RTL evidence: m_vlsit_rst_sync_scan.sv (library), two or three flops with D = 1; m_vlsit_apb_i2s_top.sv:344
- Figure: ![async_assert_sync_deassert](svg/02_async_assert_sync_deassert.svg)
- Crossings: R-22, R-23
- Risk if the assumption fails: A flop leaves reset on an unrelated edge.

### 5.2 `crossing_flop`

- RTL evidence: m_vlsit_afifo_cell_sync.sv (library), first stage with the reset of its own domain; m_vlsit_i2s_cfgsync.sv:313
- Figure: ![crossing_flop](svg/04_crossing_flop.svg)
- Crossings: R-01, R-02, R-03, R-04, R-05, R-06, R-07, R-08, R-09, R-10, R-12, R-13, R-15, R-16, R-17, R-18, R-19, R-20, R-21, R-24
- Risk if the assumption fails: The receiver sees the reset of the source as a change of the signal; a toggle then looks like an event (G-01).

### 5.3 `none`

- RTL evidence: m_vlsit_ahs4_dst.sv:90 samples the source register directly
- Figure: ![none](svg/06_no_mechanism.svg)
- Crossings: R-11, R-14
- Risk if the assumption fails: The source register clears while the receiver captures it. Only a reset of the APB domain alone inside the capture cycle can do this; the unit is disabled two or three master clock cycles later.

## 6. Tool violation summary

| Tool | Section | Rule | Severity | Count | Waived |
|---|---|---|---|---|---|
| none | - | - | - | 0 | 0 |

## 7. Groups by root cause

| Group | Root cause | Members | Paths | Verdict | Evidence |
|---|---|---|---|---|---|
| G-01 | Toggles and pointers have one half in each reset domain | R-01 to R-21 | 21 | waive | m_vlsit_i2s_cfgsync.sv:349, m_vlsit_i2s_cfgsync.sv:367 |
| G-02 | Data flops without a reset by design (MEM-001, MEM-002) | R-24 | 1 | not RDC | m_vlsit_i2s_rxdes.sv:263, m_vlsit_i2s_txser.sv:158 |

Findings register (rule R-037). Decided by the engineer in the chat; Claude prepared the review and took no decision.

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| G-01 | Medium | A reset of one domain alone creates false events, and its recovery is not tested | m_vlsit_i2s_cfgsync.sv:349, m_vlsit_i2s_cfgsync.sv:367 | waive | Waive | Nguyen Quan (user, in chat) | 2026-12-30 | accepted; section 7.2 of the specification names the false events and the recovery; TEST-064 proves the recovery on ten builds (BUG-024, closed) |
| G-02 | Low | Storage flops have no reset | m_vlsit_i2s_rxdes.sv:263, m_vlsit_i2s_txser.sv:158 | not RDC | Waive | Nguyen Quan (user, in chat) | 2026-12-30 | approved as no action: by design |

### G-01 A reset of one domain alone creates false events, and its recovery is not tested

- Members: R-01 to R-21
- Severity: Medium
- Root cause: Toggles and pointers have one half in each reset domain.
- Assessment: Every toggle and every pointer has one half in each domain. When one domain is reset alone, its half goes to 0 and the other half keeps its value. The receiver sees this as a change. A simulation of the event synchronizer with an odd number of earlier events shows it: a reset of the master clock domain alone gives one false event in each direction, a reset of the APB domain alone gives one more false event to the APB domain, and a reset of both gives none. In the IP such an event sets an interrupt cause or starts a flush. Section 7 of the specification already says that the FIFO pointers are then inconsistent and that both resets must be asserted together or the global soft reset must be written. It does not name the false events, and the global soft reset does not clear the interrupt causes. The specification lists a reset of one domain in TEST-021, but the implemented TEST-021 only sweeps the clock ratio, and TEST-048 checks only the internal reset nets. The recovery by the global soft reset is therefore a claim without a test.
- Verdict: waive
- Mechanism of the crossing: crossing_flop
- Risk if accepted: A false interrupt cause or flush, wrong FIFO levels and wrong data until the global soft reset.
- Condition that invalidates the verdict: The SoC can assert one reset alone while software does not write the global soft reset and clear the event flags afterwards.
- Owner: SoC integration
- Proposed document and test change: No RTL change proposed. Specification section 7: add that a one-domain reset can also set event flags, and that software clears them after the global soft reset. Verification: add a test of a one-domain reset, the global soft reset and normal traffic afterwards.

Simulation of `m_vlsit_event_sync` (APB clock 600 MHz, master clock 100 MHz, number of events seen):

```text
both released: to APB 0, to MCLK 0
one event each way: to APB 1, to MCLK 1
after MCLK reset alone: to APB 2, to MCLK 2
one event each way: to APB 3, to MCLK 3
after APB reset alone: to APB 4, to MCLK 3
one event each way: to APB 5, to MCLK 4
after both resets: to APB 5, to MCLK 4
```

### G-02 Storage flops have no reset

- Members: R-24
- Severity: Low
- Root cause: Data flops without a reset by design (MEM-001, MEM-002).
- Assessment: these bits are FIFO storage, FIFO read data, shift registers and captured words. Their users look at a pointer, a count or a state that has a reset, so the value after reset has no effect.
- Verdict: not RDC
- Mechanism of the crossing: crossing_flop
- Risk if accepted: None in function. A gate-level simulation shows X in unused entries.
- Condition that invalidates the verdict: New logic uses the data without its valid flag.
- Owner: IP owner

Review of the review (`vlsit_review_gate.py sample`, deterministic): sampled G-01, judged `tp` after the cited RTL was opened again. The false-negative rate cannot be measured without a second reviewer or a commercial tool.

## 8. SDC gaps

| Gap | What is missing | Where it should be added | Effect on the review |
|---|---|---|---|
| Scan modes | Recovery and removal of the reset pins when `i_dft_scan_mode` = 1 | constraints of the scan modes, owned by the SoC (TBD-005) | none in function mode |

In function mode nothing is missing: the pins are false paths (i2s_io.sdc:30) and the internal resets start at the last synchronizer
flop, so their recovery and removal are timed on the clock of the domain.

## 9. Open questions and limits

- G-01 and G-02 are decided (2026-12-30). The recovery is tested by TEST-064 (BUG-024). A flush that is pending when the master clock domain is reset alone cannot block the soft reset: the request toggle and the done toggle are equal when no flush is running, so the reset either repeats the request or gives the done event by itself. The sweep of TEST-064 confirms this.
- Not analysed: the reset source, its glitch filter and the shortest pulse of the SoC, because they are outside the IP.
- Not analysed: a commercial RDC tool, and recovery and removal timing after layout.
- The scripts `vlsit_rtl_resets.py` and `vlsit_rdc_crosscheck.py` were not run: they work per module, like the clock scripts of the CDC review. The netlist inventory replaces them.
