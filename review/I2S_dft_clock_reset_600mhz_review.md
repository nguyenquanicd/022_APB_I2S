# APB I2S 1.1: review of DFT control, clocks, resets and the 600 MHz target

Date: 2026-12-26. RTL reviewed: `0755517`. Status: plan version 1 approved on 2026-12-26 and implemented in the working tree; results in section 6. Sections 1 to 5 describe the state before the change.

Request: the frequency target is 600 MHz, and DFT scan must control every clock and reset (reset synchronizers, clock multiplexers, clock gates).

## 1. DFT control of clocks and resets

| ID | Item | Found in the RTL | Verdict |
|---|---|---|---|
| D-01 | Reset synchronizers | Two: `u_rstsync_apb` and `u_rstsync_mclk` in `rtl/m_vlsit_apb_i2s_top.sv` (lines 340 and 348). Both are `m_vlsit_rst_sync`, which has no scan bypass. | **Fix.** In scan the internal resets come from shift flops, so the tester cannot hold or release them directly. Violates RST-04. |
| D-02 | Test ports | None. | **Fix.** One static input, `i_dft_scan_mode`, is needed for D-01 (name per NAM-06). |
| D-03 | Clock multiplexers | None. The expression on `w_clk_reg` in `rtl/csr/m_vlsit_csr_i2s.sv:563` is a constant choice made by a parameter, not a multiplexer. | No RTL defect. Both flop clocks are IP inputs, so the SoC test clock controller drives them directly. |
| D-04 | Clock gates | None. Registers use enables. | No RTL defect. If synthesis inserts clock gates, their test-enable pin must be connected to the scan enable. |
| D-05 | Bit clocks | Handled as data: no flop is clocked by a bit clock or by a divided clock. | Good for scan. |
| D-06 | Edges, latches | Rising edge only. No latch in the RTL. | Good for scan. |
| D-07 | Resets made by logic | None. The FIFO software reset and the soft resets are synchronous signals. | Good for scan. |
| D-08 | FIFO storage | Flop arrays, no memory macro. | Scannable; no MBIST needed. |
| D-09 | Synchronizer cells | Instances are named `u_dont_touch_*`. The library has no scan version of the `VLSIT_CELL_SYNC_*` cells. | **Integration risk.** A `dont_touch` cell cannot be exchanged for a scan cell. The flow must map these to scannable synchronizer cells, or list them as non-scan. |
| D-10 | Constraint files | Section 17 of the specification says a `sdc/` folder is delivered. It does not exist. | **Fix.** No clock, crossing or scan-mode constraint is available. |

The library already has the module for D-01: `000_Common/rtl_lib/m_vlsit_rst_sync_scan.sv`. With `i_scan_mode = 1` its output is the reset input pin. No library change is needed.

## 2. 600 MHz estimate

Method: the flow of `017_QSPI_Controller/syn` (Yosys mapping to the open 45 nm library, then `sta.py`), with the same limits: 1,667 ps and at most 15 cells per path. One difference: the generic optimization before mapping is skipped. This is a pre-layout estimate without wires, clock tree or corners. It is not timing sign-off; another library gives other delays.

| Build | Clock | Worst path | Cells on the longest path | Registers or outputs over a limit |
|---|---|---|---|---|
| Smallest (transmit only, options off) | APB | 1,690 ps | 26 | 2 |
| Smallest | Master | 2,613 ps | 34 | 17 |
| Default | APB | 2,197 ps (about 455 MHz) | 40 | 10 |
| Default | Master | 5,557 ps (about 180 MHz) | 89 | 69 |
| Largest (4 + 4 lines, FIFO depth 64, 3-stage synchronizers) | APB | 2,377 ps | 43 | 260, of which 228 are FIFO storage words over the cell limit only |
| Largest | Master | 6,408 ps (about 156 MHz) | 107 | 158 |

**APB clock.** One chain causes the main violations: synchronized Gray count, binary conversion, multiplication by the number of lines, subtraction, watermark compare, then the interrupt, DMA request and read data. A register after the multiplication and one after the level cut it. In the largest build the FIFO read path of `001_AsyncGrayFIFO` is also over (1,732 ps); that is a shared IP.

**Master clock.** The bit tick, slot and bit counters, frame decision, FIFO admission, pointer update and memory read are all done in one cycle. This cannot be corrected with constraints or small edits. A pipeline is needed, and it delays the slave transmitter's data after the bit clock edge. Every added cycle therefore raises the minimum master-clock to bit-clock ratio (now 8 or 10, DEC-031) by about 2, and it also affects the smallest divider of a master.

**Synchronizer depth.** At 600 MHz a flop has less time to settle, so `PARA_I2S_SYNC_DEPTH = 3` is recommended. The default is 2. The required depth must be confirmed with the metastability data of the target library.

## 3. Plan, version 1

Scope: 600 MHz on the APB clock. The master clock keeps the existing goal of 100 MHz (PPA-001).

| Step | Change | Files |
|---|---|---|
| 1 | Add `i_dft_scan_mode`; replace both reset synchronizers by `m_vlsit_rst_sync_scan` | `rtl/m_vlsit_apb_i2s_top.sv`, `rtl/filelist.f` |
| 2 | Register the popped and pushed word counts and the FIFO level on the APB side; align the flush | `rtl/m_vlsit_i2s_txfifo.sv`, `rtl/m_vlsit_i2s_rxfifo.sv`, and `rtl/m_vlsit_i2s_regctl.sv` if the compare needs its own stage |
| 3 | Add `sdc/`: 600 MHz APB clock, 100 MHz master clock, asynchronous groups, crossing limits, scan mode set to 0 for functional timing | new constraint files |
| 4 | Tests: resets follow the pins in scan mode; normal reset is unchanged; no DMA over-request, lost watermark or wrong level after a flush | `verification/` |
| 5 | Full regression, lint, rule check and the same timing estimate, before and after | reports |
| 6 | Specification: frequency (TBD-002, TBD-004, ASM-006), DFT (TBD-005, section 16), new port, level latency | `spec/`, `rtl_ip_report.md` |

Effects on users of the IP:

- Every instance must connect `i_dft_scan_mode` (0 without scan).
- Level, watermark interrupt and DMA request react one or two APB cycles later. The register map and the software sequence do not change.
- The DMA handshake must not see a stale level after an acknowledge. This is the main functional risk of step 2 and has its own test.

Not proven yet: that step 2 reaches 1,667 ps and 15 cells in the default build. Step 5 measures it. The largest build may still miss the target because of the shared FIFO; that would be reported, not changed, under this plan.

## 4. Alternative: 600 MHz on the master clock too

This needs a redesign of the frame engine, serializer and FIFO read into a pipeline, new minimum ratios, and probably a larger minimum divider. The example of the specification (12.288 MHz master clock, divider 2, 3.072 MHz bit clock) may no longer work. It needs its own plan.

## 5. Not covered

CDC, RDC, scan insertion, fault coverage and signed-off timing were not run; the commercial tools and the target library are not available here.

## 6. Results, 2026-12-26

| Build | APB before | APB now | Limit 1,667 ps and 15 cells |
|---|---|---|---|
| Smallest | 1,690 ps | 1,067 ps, 13 cells | Met |
| Default | 2,197 ps | 1,483 ps, 20 cells | Delay met; 2 registers have more than 15 cells |
| Largest | 2,377 ps | 1,814 ps, 32 cells | **Not met**: 174 registers over a limit; the worst path is the read path of the shared FIFO `001_AsyncGrayFIFO` |

This is the same estimate as in section 2, not timing sign-off. The master clock stays within its goal of 100 MHz (worst estimate 6,808 ps).

- Scan control: both internal resets follow their pins in scan mode without a clock edge (TEST-048).
- Tests: 29,202 checks in 156 runs, 0 failed. 50 of 51 injected bugs caught; the other one is equivalent.
- The new tests found an older defect, BUG-013. Plan version 5 corrects it (`rtl_ip_report.md`, section 9.6).

Details: `rtl_ip_report.md`, section 9.5.

**Update of 2026-12-27 (plan version 6, DEC-035).** The path of the largest build is cut inside this IP; the shared FIFO is not changed. Same kind of estimate, worst path of the APB clock:

| Build | Method | Version 1.1 | Plan version 6 | Limit 1,667 ps |
|---|---|---|---|---|
| Default | APB logic mapped for its own clock | 1,291 ps, 16 cells | 1,285 ps, 16 cells | Met |
| Largest | APB logic mapped for its own clock | 1,759 ps, 29 cells | 1,624 ps, 23 cells | Met, 43 ps left |
| Default | Whole design mapped at once | 1,390 ps, 20 cells | 1,527 ps, 18 cells | Met |
| Largest | Whole design mapped at once | 1,819 ps, 31 cells | 1,705 ps, 26 cells | **38 ps over** |

The goal of 15 cells is still not met. The result is near the limit and depends on the mapping, so only a synthesis with the project library can decide it. Details: `rtl_ip_report.md`, section 9.7.
