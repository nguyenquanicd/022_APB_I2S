# Review package for tests and waveforms (rule R-284)

| Item | Value |
|---|---|
| Design | `m_vlsit_apb_i2s_top`, version 1.1, RTL of 2026-12-30 with the correction of BUG-019 |
| Reviewer | Nguyen Quan |
| Prepared by | Claude (AI). An AI can prepare and advise, but its opinion is not the review |
| Prepared on | 2026-12-30 |
| Status | **Open: no test and no waveform is reviewed yet** |

## How to use this package

1. Section 1 has the ten tests with the highest risk. Look at each waveform, compare it with the text, and read the source of the test. This is the most important part.
2. Section 2 has all other tests in a short form.
3. Section 3 has points that need your attention. Please decide them.
4. Write your conclusion into the empty columns here or in [review_ledger.csv](review_ledger.csv): `approved`, `rejected` or `needs-info`, with name and date. An empty field means not reviewed.

The waveforms are drawn from the simulation. They show what the design does, not what it should do. Compare them with the specification.

## 1. The ten tests with the highest risk

### 1.1 TEST-059: slave start, frame sync beside the bit clock

| Item | Content |
|---|---|
| Risk | A slave can start one bit late when the frame sync comes after the bit clock edge; all later samples are then shifted (BUG-014). |
| Requirements | REQ-FUNC-004 to REQ-FUNC-008, REQ-FUNC-018, REQ-FUNC-022 |
| Stimulus | Start of a slave with a frame sync 0 to 45 % of the bit clock period after the launch edge, or 0.4 master clock cycles before it; all formats, both clock polarities, smallest legal ratio and ratio 24, 4 phases of the master clock |
| Expected | The first frame is taken from its first bit in both directions; no sync error |
| Source | [`i2s_start.svh:297`](../../verification/env/legacy_tb/i2s_start.svh#L297) |
| Result | 432 checks in the default build, 1,440 in all 10 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M61, M62 |
| What to look at | The frame sync falls in the middle of the bit, near the sample edge. `w_ws_edge` is one cycle long, and the state goes from ARM to RUN with it, before the next `w_tick_l`. If the state changed one launch edge later, the data would be one bit late. |

![TEST-059](../../verification/docs/wf_test_059.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.2 TEST-055: codec TLV320AIC3104 as clock master

| Item | Content |
|---|---|
| Risk | The same fault with the timing of a real codec as clock master. |
| Requirements | REQ-FUNC-018, REQ-FUNC-022 |
| Stimulus | The same codec as clock master: bit clock half period 40 to 100 ns with the times for 3.3 V and 1.1 V; frame sync at its latest time |
| Expected | Every word above the limit of section 7.1; every word with the late frame sync at 10 start phases (BUG-014); measured set-up time |
| Source | [`i2s_devs.svh:256`](../../verification/env/legacy_tb/i2s_devs.svh#L256) |
| Result | 411 checks in the default build, 1,145 in all 7 builds that run it; 0 failed |
| Shown to find faults | None in this test. It found BUG-014 before the correction; TEST-059 catches M61 and M62 |
| What to look at | The frame sync comes 50 ns after the falling bit clock edge. The unit starts at this edge, inside the same bit; `reg_ws_pend` stays low. |

![TEST-055](../../verification/docs/wf_test_055.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.3 TEST-064: recovery after a reset of one clock domain

| Item | Content |
|---|---|
| Risk | A reset of one clock domain alone can leave false events or a wrong FIFO level (BUG-024). |
| Requirements | REQ-RESET-001, REQ-RESET-002, REQ-FUNC-025, REQ-CDC-001, REQ-CDC-002, REQ-CDC-003, REQ-CDC-004 |
| Stimulus | Reset of the APB domain alone and of the master clock domain alone, with stopped and with running units and different toggle states; then unit enables cleared, global soft reset, causes cleared, traffic without another hardware reset |
| Expected | The soft reset ends; FIFOs empty, units idle; no event cause after the clearing; every word of the following traffic correct in both directions |
| Source | [`i2s_fifo.svh:314`](../../verification/env/legacy_tb/i2s_fifo.svh#L314) |
| Result | 605 checks in the default build, 6,687 in all 10 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M76 |
| What to look at | `tx_und` rises just after the reset although the level is not 0, and the level is wrong after it. The frame-done cause `frm` can also be set falsely. Then: both unit controls are cleared, the soft reset event comes, the level goes to 0, the raw causes are cleared and stay 0. |

![TEST-064](../../verification/docs/wf_test_064.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.4 TEST-063: underrun and overrun while a unit stops

| Item | Content |
|---|---|
| Risk | A slave that is stopping sent old FIFO data after an underrun (BUG-019). |
| Requirements | REQ-FUNC-012, REQ-FUNC-014, REQ-FUNC-015, REQ-FUNC-026, REQ-FUNC-027 |
| Stimulus | Auto restart off; slave and master; enable cleared inside a frame that then has an underrun or an overrun; for the overrun, words are read to make room; 2 and 4 slots, partial slot masks, data width equal to and below the slot width |
| Expected | Zeros in every slot without a word; no word of the frame stored after the overrun; words before the error in order; cause set; busy falls after the frame |
| Source | [`i2s_fifo.svh:223`](../../verification/env/legacy_tb/i2s_fifo.svh#L223) |
| Result | 330 checks in the default build, 1,035 in all 10 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M75 |
| What to look at | `i_err` in state STOP sets `reg_skip`. From there `o_sdo[0]` stays 0 until the unit is OFF. Before the correction old data was on the line. |

![TEST-063](../../verification/docs/wf_test_063.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.5 TEST-050: slave enabled inside a running frame

| Item | Content |
|---|---|
| Risk | A slave that is enabled inside a running frame can start in the middle of it (BUG-013). |
| Requirements | REQ-FUNC-001 to REQ-FUNC-008, REQ-FUNC-012, REQ-FUNC-018, REQ-FUNC-022 |
| Stimulus | Enable a slave receiver and a slave transmitter at 24 places of a running frame, in all formats and both clock polarities, also after a format with the opposite frame sync level |
| Expected | The first frame begins after the enable; words in order from slot 0; no sync error |
| Source | [`i2s_start.svh:50`](../../verification/env/legacy_tb/i2s_start.svh#L50) |
| Result | 1224 checks in the default build, 3,978 in all 10 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M52 |
| What to look at | The enable comes while the frame sync is active. The unit waits in ARM until the next rising frame sync. The first `w_rx_push` comes only after a complete slot. |

![TEST-050](../../verification/docs/wf_test_050.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.6 TEST-051: start on a shared clock

| Item | Content |
|---|---|
| Risk | Two units on one clock: a wrong start edge or a wrong pin level gives a shift or a sync error (BUG-013, BUG-015). |
| Requirements | REQ-FUNC-012, REQ-FUNC-019, REQ-FUNC-022, REQ-FUNC-025 |
| Stimulus | Start on the clock of the other unit in both directions and with a group start, with all four levels of the unused pins; global soft reset at 40 places of a frame with divider 1, then new words through the internal loopback; the same reset with the units disabled first |
| Expected | Words right from the first frame on, also after the soft reset; no activity before the clock master starts; no sync error, except after a soft reset that reached the slave before the clock master (ASM-028); none at all with the sequence of step S14 |
| Source | [`i2s_start.svh:170`](../../verification/env/legacy_tb/i2s_start.svh#L170) |
| Result | 684 checks in the default build, 1,812 in all 6 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M53, M54 |
| What to look at | The unused pins are high and have no effect. The receiver takes `o_eff_ws` and starts at its first falling edge, with one push for each slot. |

![TEST-051](../../verification/docs/wf_test_051.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.7 TEST-062: errors and recoveries in random order

| Item | Content |
|---|---|
| Risk | Receive errors in random order, then two transmit errors in a fixed order: a unit that does not recover, or a cause for the wrong unit. See P-7 for the limits. |
| Requirements | REQ-FUNC-012 to REQ-FUNC-015, REQ-FUNC-022, REQ-FUNC-023, REQ-FUNC-025, REQ-FUNC-030, REQ-FUNC-032, REQ-FUNC-037, REQ-FUNC-038 |
| Stimulus | False frame sync, stopped bit clock, overrun of both FIFOs, silence, flush, soft reset and line change in random order |
| Expected | Cause and flag of the right unit; level 0 after the flush; words in order after the recovery; models MDL-07 and MDL-08 judge every cycle |
| Source | [`i2s_models.svh:265`](../../verification/env/legacy_tb/i2s_models.svh#L265) |
| Result | 319 checks in the default build, 1,117 in all 10 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M73, M74 |
| What to look at | The level stops at 15 because the frame does not fit. `o_ovr_q` is one pulse and sets `reg_skip`; nothing is stored after it. After the recovery the level is 0 and the state is ARM again. |

![TEST-062](../../verification/docs/wf_test_062.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.8 TEST-060: DMA in both directions at the same time

| Item | Content |
|---|---|
| Risk | DMA: a lost or repeated request loses or repeats a word. |
| Requirements | REQ-FUNC-016, REQ-FUNC-028 to REQ-FUNC-030, REQ-IF-012, INV-006 |
| Stimulus | DMA of both units at the same time: random watermarks, burst lengths, single transfers and acknowledge lengths; APB period 7.3, 13 and 40 ns |
| Expected | Every word once and in order, no overrun, no empty read; models MDL-07 and MDL-08 judge every cycle |
| Source | [`i2s_models.svh:71`](../../verification/env/legacy_tb/i2s_models.svh#L71) |
| Result | 162 checks in the default build, 516 in all 9 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M63 to M66 |
| What to look at | `o_dma_rx_req` rises at level 4 (the watermark) and stays high until the acknowledge. Each output falls one cycle after the acknowledge rises and stays low until it ends. The last single falls because the FIFO is empty. The level falls by one for each word. The figure shows the receive side; the transmit side is quiet. |

![TEST-060](../../verification/docs/wf_test_060.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.9 TEST-052: FIFO accesses at the smallest APB distance

| Item | Content |
|---|---|
| Risk | A read at the smallest APB distance can take a word twice or read an empty FIFO (DEC-035). |
| Requirements | REQ-FUNC-012, REQ-FUNC-013, REQ-FUNC-016, REQ-FUNC-025, REQ-FUNC-028, REQ-FUNC-029, REQ-FUNC-030 |
| Stimulus | Continuous reads of an almost empty receive FIFO; reads and writes at the smallest APB distance over all lines; flush, soft reset and a write of the line register in the cycle after a read; processor reads at the moment at which the next word arrives |
| Expected | No word lost, repeated or out of order; level right after every access; no DMA request and no single after the last word |
| Source | [`i2s_fifo.svh:70`](../../verification/env/legacy_tb/i2s_fifo.svh#L70) |
| Result | 450 checks in the default build, 1,622 in all 10 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M55, M56, M58, M60, and M57 with 4 lines |
| What to look at | Only one read is accepted (`w_rx_acc`), and `reg_rx_pop` follows one cycle later. The level shows 1 in the cycle of `reg_rx_pop`, when the word is already leaving. `o_rx_empty` stays 1 all the time, because it counts a word that is just being taken as gone; the read is accepted from the FIFO itself (DEC-033, DEC-035). |

![TEST-052](../../verification/docs/wf_test_052.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

### 1.10 TEST-061: random register and interrupt traffic

| Item | Content |
|---|---|
| Risk | A register error or an interrupt on the wrong pin. |
| Requirements | REQ-IF-003 to REQ-IF-006, REQ-IF-009, REQ-IF-010, REQ-IF-013, REQ-FUNC-024, REQ-REG-005 to REQ-REG-008 |
| Stimulus | Random register accesses with byte lanes, wrong addresses and both values of `i_slverr_en`; injection, clear and enable of causes while both units run; clear of the frame-done cause without a pause |
| Expected | Register values, error responses, interrupt pins; one interrupt for each frame; models MDL-07 and MDL-08 judge every cycle |
| Source | [`i2s_models.svh:157`](../../verification/env/legacy_tb/i2s_models.svh#L157) |
| Result | 108 checks in the default build, 414 in all 10 builds that run it; 0 failed |
| Shown to find faults | Injected bugs M67 to M72 |
| What to look at | `o_irq` and `o_irq_tx` rise together; `o_irq_rx` rises later. The figure does not show the causes: the shared causes sync, hung and frm drive both unit pins (REQ-IF-013), so compare the pins with the check P61-4 in the source. |

![TEST-061](../../verification/docs/wf_test_061.svg)

| Source reviewed | Waveform reviewed | Conclusion | Name | Date | Remarks |
|---|---|---|---|---|---|
| | | | | | |

## 2. All other tests

"Checks" is the number in the default build (three seeds together); "Builds" is the number of the ten builds in which the test makes checks. All results: 0 failed.

| Test | Subject | Source | Checks | Builds | Waveform | Conclusion | Name, date | Remarks |
|---|---|---|---:|---:|---|---|---|---|
| TEST-001 | reset and capability | [`i2s_tests.svh:36`](../../verification/env/legacy_tb/i2s_tests.svh#L36) | 87 | 10 | - | | | |
| TEST-003/005 | transmit formats | [`i2s_tests.svh:205`](../../verification/env/legacy_tb/i2s_tests.svh#L205) | 378 | 8 | [WF-003](../../spec/figures/wf_003_i2s_tx_master.svg), [WF-005](../../spec/figures/wf_005_fmt_i2s_lj.svg), [WF-006](../../spec/figures/wf_006_pcm_tdm_mask.svg) | | | |
| TEST-004 | slave at ratio 8 | [`i2s_tests.svh:236`](../../verification/env/legacy_tb/i2s_tests.svh#L236) | 54 | 10 | - | | | |
| TEST-004/005 | receive formats | [`i2s_tests.svh:221`](../../verification/env/legacy_tb/i2s_tests.svh#L221) | 378 | 9 | [WF-004](../../spec/figures/wf_004_i2s_rx_slave.svg) | | | |
| TEST-006 | data width, alignment, packing | [`i2s_tests.svh:250`](../../verification/env/legacy_tb/i2s_tests.svh#L250) | 720 | 10 | - | | | |
| TEST-007 | lines, slot masks, word order | [`i2s_tests.svh:273`](../../verification/env/legacy_tb/i2s_tests.svh#L273) | 432 | 10 | - | | | |
| TEST-008 | mask change, tri-state | [`i2s_tests.svh:292`](../../verification/env/legacy_tb/i2s_tests.svh#L292) | 387 | 7 | [WF-007](../../spec/figures/wf_007_mask_change.svg) | | | |
| TEST-009 | transmit underrun | [`i2s_tests.svh:350`](../../verification/env/legacy_tb/i2s_tests.svh#L350) | 42 | 7 | [WF-009](../../spec/figures/wf_009_tx_underrun_auto.svg) | | | |
| TEST-010 | receive overrun | [`i2s_tests.svh:410`](../../verification/env/legacy_tb/i2s_tests.svh#L410) | 39 | 9 | [WF-010](../../spec/figures/wf_010_rx_overrun_err.svg) | | | |
| TEST-011 | watermark causes | [`i2s_tests.svh:472`](../../verification/env/legacy_tb/i2s_tests.svh#L472) | 39 | 10 | - | | | |
| TEST-012 | frame sync error, hung clock | [`i2s_tests.svh:539`](../../verification/env/legacy_tb/i2s_tests.svh#L539) | 27 | 9 | [WF-012](../../spec/figures/wf_012_sync_hung.svg) | | | |
| TEST-013 | bit clock divider, start and stop | [`i2s_tests.svh:579`](../../verification/env/legacy_tb/i2s_tests.svh#L579) | 378 | 10 | [WF-008](../../spec/figures/wf_008_unit_start.svg) | | | |
| TEST-014 | shared clock, independent units | [`i2s_tests.svh:601`](../../verification/env/legacy_tb/i2s_tests.svh#L601) | 24 | 6 | - | | | |
| TEST-015 | on-demand frame start | [`i2s_tests.svh:666`](../../verification/env/legacy_tb/i2s_tests.svh#L666) | 39 | 8 | [WF-011](../../spec/figures/wf_011_ondemand.svg) | | | |
| TEST-016 | interrupt registers | [`i2s_tests.svh:717`](../../verification/env/legacy_tb/i2s_tests.svh#L717) | 318 | 10 | [WF-015](../../spec/figures/wf_015_irq_four.svg) | | | |
| TEST-017 | DMA handshake | [`i2s_tests.svh:798`](../../verification/env/legacy_tb/i2s_tests.svh#L798) | 51 | 9 | [WF-013](../../spec/figures/wf_013_dma_burst.svg), [WF-014](../../spec/figures/wf_014_dma_single.svg) | | | |
| TEST-018 | APB access behavior | [`i2s_tests.svh:79`](../../verification/env/legacy_tb/i2s_tests.svh#L79) | 120 | 10 | [WF-001](../../spec/figures/wf_001_apb_rw.svg), [WF-002](../../spec/figures/wf_002_apb_error.svg) | | | |
| TEST-019 | data registers, full and empty | [`i2s_tests.svh:153`](../../verification/env/legacy_tb/i2s_tests.svh#L153) | 21 | 10 | - | | | |
| TEST-020 | soft reset, flush, reset in operation | [`i2s_tests.svh:883`](../../verification/env/legacy_tb/i2s_tests.svh#L883) | 39 | 8 | [WF-016](../../spec/figures/wf_016_stop_flush.svg), [WF-017](../../spec/figures/wf_017_reset.svg) | | | |
| TEST-021 | clock ratios and phases | [`i2s_tests.svh:952`](../../verification/env/legacy_tb/i2s_tests.svh#L952) | 210 | 10 | - | | | |
| TEST-022 | absent units and features | [`i2s_tests.svh:968`](../../verification/env/legacy_tb/i2s_tests.svh#L968) | 3 | 10 | - | | | |
| TEST-023 | configuration of a running unit | [`i2s_tests.svh:1098`](../../verification/env/legacy_tb/i2s_tests.svh#L1098) | 15 | 7 | - | | | |
| TEST-024 | frame grid | [`i2s_feat.svh:41`](../../verification/env/legacy_tb/i2s_feat.svh#L41) | 330 | 8 | - | | | |
| TEST-025 | slot order after an error | [`i2s_feat.svh:165`](../../verification/env/legacy_tb/i2s_feat.svh#L165) | 180 | 10 | - | | | |
| TEST-026 | shared data line | [`i2s_feat.svh:186`](../../verification/env/legacy_tb/i2s_feat.svh#L186) | 24 | 7 | - | | | |
| TEST-027 | frame larger than the FIFO | [`i2s_feat.svh:228`](../../verification/env/legacy_tb/i2s_feat.svh#L228) | 48 | 8 | - | | | |
| TEST-028 | mute | [`i2s_feat.svh:518`](../../verification/env/legacy_tb/i2s_feat.svh#L518) | 36 | 7 | [WF-018](../../spec/figures/wf_018_mute.svg) | | | |
| TEST-029 | silence detector | [`i2s_feat.svh:561`](../../verification/env/legacy_tb/i2s_feat.svh#L561) | 144 | 8 | - | | | |
| TEST-030 | mono | [`i2s_feat.svh:638`](../../verification/env/legacy_tb/i2s_feat.svh#L638) | 144 | 9 | - | | | |
| TEST-031 | sign extension | [`i2s_feat.svh:657`](../../verification/env/legacy_tb/i2s_feat.svh#L657) | 60 | 8 | - | | | |
| TEST-032 | data line enables | [`i2s_feat.svh:692`](../../verification/env/legacy_tb/i2s_feat.svh#L692) | 432 | 9 | [WF-021](../../spec/figures/wf_021_line_write.svg) | | | |
| TEST-033 | internal loopback | [`i2s_feat.svh:755`](../../verification/env/legacy_tb/i2s_feat.svh#L755) | 492 | 5 | [WF-019](../../spec/figures/wf_019_loopback.svg) | | | |
| TEST-034 | group start | [`i2s_feat.svh:799`](../../verification/env/legacy_tb/i2s_feat.svh#L799) | 102 | 8 | [WF-020](../../spec/figures/wf_020_group_start.svg) | | | |
| TEST-035 | interrupt outputs per unit | [`i2s_feat.svh:837`](../../verification/env/legacy_tb/i2s_feat.svh#L837) | 108 | 10 | - | | | |
| TEST-037 | recovery from a dead bit clock | [`i2s_feat.svh:855`](../../verification/env/legacy_tb/i2s_feat.svh#L855) | 12 | 10 | - | | | |
| TEST-038 | options that are not built | [`i2s_feat.svh:876`](../../verification/env/legacy_tb/i2s_feat.svh#L876) | 0 | 1 | - | | | |
| TEST-040 | enabled again while stopping | [`i2s_cov.svh:69`](../../verification/env/legacy_tb/i2s_cov.svh#L69) | 549 | 8 | - | | | |
| TEST-041 | reserved frame formats 6 and 7 | [`i2s_cov.svh:150`](../../verification/env/legacy_tb/i2s_cov.svh#L150) | 168 | 10 | - | | | |
| TEST-042 | missing frame sync | [`i2s_cov.svh:163`](../../verification/env/legacy_tb/i2s_cov.svh#L163) | 48 | 10 | - | | | |
| TEST-043 | hung bit clock | [`i2s_cov.svh:189`](../../verification/env/legacy_tb/i2s_cov.svh#L189) | 48 | 10 | - | | | |
| TEST-044 | disable and flush in the error state | [`i2s_cov.svh:217`](../../verification/env/legacy_tb/i2s_cov.svh#L217) | 108 | 10 | - | | | |
| TEST-045 | disable at every place of a frame | [`i2s_cov.svh:284`](../../verification/env/legacy_tb/i2s_cov.svh#L284) | 72 | 8 | - | | | |
| TEST-046 | complete frame after an underrun or overrun | [`i2s_cov.svh:372`](../../verification/env/legacy_tb/i2s_cov.svh#L372) | 189 | 8 | - | | | |
| TEST-047 | slave with automatic restart: error inside a frame larger than the FIFO | [`i2s_feat.svh:346`](../../verification/env/legacy_tb/i2s_feat.svh#L346) | 21 | 7 | - | | | |
| TEST-048 | reset control in scan mode | [`i2s_feat.svh:389`](../../verification/env/legacy_tb/i2s_feat.svh#L389) | 36 | 10 | - | | | |
| TEST-049 | level and DMA request right after a transfer | [`i2s_feat.svh:431`](../../verification/env/legacy_tb/i2s_feat.svh#L431) | 186 | 10 | - | | | |
| TEST-053 | codec TLV320AIC3104 as slave | [`i2s_devs.svh:144`](../../verification/env/legacy_tb/i2s_devs.svh#L144) | 168 | 6 | [figure](../../verification/docs/wf_test_053.svg) | | | |
| TEST-054 | codecs in DSP and TDM mode | [`i2s_devs.svh:196`](../../verification/env/legacy_tb/i2s_devs.svh#L196) | 66 | 6 | [figure](../../verification/docs/wf_test_054.svg) | | | |
| TEST-056 | converter PCM5102A | [`i2s_devs.svh:340`](../../verification/env/legacy_tb/i2s_devs.svh#L340) | 72 | 7 | [figure](../../verification/docs/wf_test_056.svg) | | | |
| TEST-057 | two microphones SPH0645LM4H-B | [`i2s_devs.svh:397`](../../verification/env/legacy_tb/i2s_devs.svh#L397) | 90 | 7 | [figure](../../verification/docs/wf_test_057.svg) | | | |
| TEST-058 | I2S controller of Analog Devices | [`i2s_devs.svh:494`](../../verification/env/legacy_tb/i2s_devs.svh#L494) | 180 | 7 | [figure](../../verification/docs/wf_test_058.svg) | | | |
| TEST-RND | constrained random | [`i2s_tests.svh:996`](../../verification/env/legacy_tb/i2s_tests.svh#L996) | 991 | 10 | - | | | |
| FLOW-001 | duplex stream, DMA, interrupts | [`i2s_tests.svh:1032`](../../verification/env/legacy_tb/i2s_tests.svh#L1032) | 111 | 6 | - | | | |

TEST-036 (18 parameter sets that must be refused or accepted) is a script, `verificationillegal.sh`: 0 failed. TEST-039 is the RTL rule check and lint.

## 3. Points that need your attention

None of these points is a failed test. Points P-1 to P-6 were found while this package was prepared. Points P-7 to P-14 come from an independent AI reviewer (Claude, advisory only) who read the ten tests of section 1 against the specification; each was checked again in the source before it was written here.

| No. | Point | What could go unnoticed | Your decision |
|---|---|---|---|
| P-1 | REQ-PERF-001 (no loss while the service latency is inside the limits of section 13) has no test of its own. The specification gives it to TEST-023 as a "service latency sweep", and this sweep does not exist | The limits PERF-002 and PERF-003 are shown only by calculation | |
| P-2 | The source uses the number TEST-023 for "configuration of a running unit". This is the content of TEST-002 in the specification | The trace from the requirement to the test is wrong for two numbers | |
| P-3 | TEST-037 has 4 checks, fewer than the five of rule R-286. TEST-022 and TEST-038 have 1 and 0 checks in the default build, because they test units and options that are not built; they check more in the other builds | A PASS of TEST-038 in the default build says nothing | |
| P-4 | Model check DM-02 (a DMA request rises when the watermark condition holds) accepts both values in 99 % of the cycles, and no injected bug is caught by it. DM-06 accepts both in 94 % and RM-05 in 57 %. The models watch every cycle, but they do not decide in every cycle | A late or missing request; the directed DMA tests are the real protection | |
| P-5 | The independent models alone miss ten of the 75 injected bugs (M08, M15, M23, M24, M32, M41, M45, M46, M51, M53). The directed tests catch them, or an equal bug in another group | The models are not enough without the directed tests | |
| P-6 | The tests, the waveforms and the text next to them were made by the same AI | An error of understanding could be in all three. This is why your own look matters | |
| P-7 | TEST-062: in the random part only the receiver runs. The errors of the transmitter come later in a fixed order with the receiver stopped (`i2s_models.svh:339`). No action checks an underrun, although the header names REQ-FUNC-014. The line action writes the reset value (`:306`). The word order is checked only after a soft reset (`:329`) | A fault that needs errors in both units at the same time; a slot shift that stays until a soft reset | |
| P-8 | TEST-061: checks P61-6 and P61-7 accept one interrupt more or less in about 40 frames (`i2s_models.svh:217`). P61-4 skips a case without a count when two status reads differ (`:201`). Writes to unmapped addresses and non-secure accesses are not in this test (TEST-018 has them) | One interrupt lost in 40 frames | |
| P-9 | TEST-051: check N51-6 excuses a sync error when the slave was reset before the clock master (ASM-028). It takes both times from signals inside the design, and accepts any difference, not only the one cycle of ASM-028 (`i2s_start.svh:236`) | A sync error with another cause at the same place | |
| P-10 | TEST-064: the external clocks are stopped before the recovery sequence (`i2s_fifo.svh:343`). Check O64-6 needs one false event over both domains together | A recovery while an external clock master goes on, which is a likely case in a product | |
| P-11 | TEST-055: the late frame sync is used only with a bit clock period of 200 ns (`i2s_devs.svh:262`). The comparison allows up to six missing words at the start (`:275`) | A unit that starts up to three frames late. TEST-059 checks the start frame exactly | |
| P-12 | TEST-052: check O52-10 passes also when no request was seen; the number is only printed (`i2s_fifo.svh:161`) | A run that never reached the case | |
| P-13 | TEST-063: the directed checks accept a stop before the end of the frame, and the receive part is left out when the depth is not a multiple of the enabled slots | A cut last frame. TEST-045 and TEST-046 check the complete frame, but not for this case | |
| P-14 | TEST-059: for some formats the first transmitted bit can be wrong at a long frame sync delay. The test hides or only prints this, because section 7.1 of the specification allows it | Nothing, if you agree with section 7.1 | |

