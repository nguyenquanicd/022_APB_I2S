# APB I2S: specification and RTL review, feature gap, proposal

| Item | Value |
|---|---|
| Date | 2026-12-23 |
| Reviewed | `spec/VLSIT_APB_I2S_HDS.md` v0.1, `spec/I2S_CSR.json`, all hand-written files of `rtl/` (IP version 1.0) |
| Method | Source reading only. No lint, simulation, CDC or synthesis was run, and no RTL was changed. |
| Status | Findings and features await the owner's decision |

## 1. Summary

- The IP is already ahead of the vendor databook in most areas: independent transmit and receive units, a generic frame of up to 32 slots, 8 to 32-bit slots, multi-line TDM, packing, on-demand start, hung-clock and frame-sync checks.
- Five functions of the databook are useful and missing: continuous framing on underrun, per-line enable, bit clock gating, separate interrupt outputs, and channels longer than 32 bit clocks.
- The review found 7 issues and some smaller points (section 2). The most important are the master restart in the middle of a frame (BUG-001) and the data line that stays driven on a shared TDM bus (BUG-002).
- The largest architectural limit is the slave clock ratio (section 3). It is a separate decision, not a small feature.

## 2. Findings

Status of every item: PENDING (owner decision). "Evidence" is source reading, not simulation.

| ID | Severity | Finding | Evidence | Proposed action |
|---|---|---|---|---|
| BUG-001 | High | After an underrun or overrun with `auto` = 1, a **master** aborts the frame, forces the frame sync inactive, and starts a new frame at any later launch tick once the FIFO is ready. REQ-FUNC-014 and REQ-FUNC-015 require a restart at a frame boundary, while the FSM text (spec line 1186) and OP-007/OP-008 describe the abandoned frame, so the specification itself must be made consistent. The codec sees a truncated frame and a phase jump of the frame sync. A unit sharing this clock is disturbed too. Slaves are not affected, because they wait for the external sync. TEST-009 checks only the order of the data after the restart. | `rtl/m_vlsit_i2s_frame.sv:468`, `:522`, `:591`, `:658` | Fix together with F-01 |
| BUG-002 | High on a shared bus | With `tri` = 1 the data output enable is low only in a masked slot of an active frame. In ARM, in ERR and in the prelude bit, the unit drives zeros, so it can fight another device on a shared TDM line. ERR lasts until software acts. ASM-022 describes this behavior and is still marked "confirm"; the port table says "low in masked slots and while stopped". | `rtl/m_vlsit_i2s_txser.sv:108`, `rtl/m_vlsit_i2s_frame.sv:603` | Release the line whenever no enabled slot is active and `tri` = 1 |
| BUG-003 | Medium | A frame with more words per line than the FIFO depth never becomes "ready". With `ondem` = 1 the unit never starts; with `auto` = 1 it never restarts. The **default build** allows this: 32 slots with depth 16. The software rules in section 11.2 do not mention it. | `rtl/m_vlsit_i2s_txfifo.sv:173`, `rtl/m_vlsit_i2s_rxfifo.sv:203` | Add the software rule, or limit the ready threshold to the FIFO depth |
| BUG-004 | Medium | REQ-PARAM-001 (illegal parameters rejected at elaboration) is not implemented: no elaboration check exists in the RTL. TEST-022 covers only absent features. | No `$error` or `$fatal` in `rtl/` | Add elaboration checks in the top |
| BUG-005 | Medium | `rtl/filelist.f` does not list `m_vlsit_rst_sync`, `m_vlsit_event_sync` and `m_vlsit_afifo_cell_sync`, which the RTL instantiates. The specification says that they are listed. | `rtl/filelist.f`; `000_Common/rtl_lib/` | Add the files |
| BUG-006 | Medium | The delivered testbench cannot run as stored: the scripts were renamed (`verificationbuild.sh`) and still use the old relative paths and another machine's tool paths. The logs and waveforms cited in the report are absent, and so are the `sdc`, `lint`, `cdc` and `rdc` folders. The PASS results of 2026-11-21 therefore cannot be reproduced from this repository. | `verification/env/`, `verification/docs/verificationREADME.md` | Restore a runnable environment before changing RTL |
| BUG-007 | Low | A slave that is disabled inside a frame while its bit clock is dead stays busy until a soft reset. Software sequence S14 polls busy without a time-out. | `rtl/m_vlsit_i2s_frame.sv:533` to `:565` | Document the soft reset in S14 |

Specification notes:

- REF-006 cites the 1996 Philips revision. NXP reissued it as UM11732 Rev. 3.0 (17 February 2022). Its revision history lists a new format and the terms Controller and Target, and no technical change.
- `data_w` larger than `slot_w` is forbidden by a software rule only (section 11.2). The receiver then never completes a word and stores nothing, while REQ-FUNC-009 asks for a shorter word to be stored zero padded. A configuration error flag, or F-12, would close this gap.
- With packing and an odd number of enabled slots, the last receive sample of the frame is dropped without a flag (ASM-020).
- A unit that shares the other unit's clock launches data a few master clock cycles late because of its synchronizers. The minimum divider for this mode is not specified (TBD-001).
- Many assumptions still say "confirm" or "open", including ASM-001 to ASM-003, ASM-008, ASM-009, ASM-018 to ASM-022, and TBD-001 to TBD-006.

## 3. Architectural limit: the slave clock ratio

All serial logic runs on the master clock, and a slave needs a master clock of at least 8 times the bit clock (REQ-FUNC-018). The specified master clock range ends at 100 MHz.

| Stream, 32-bit slots | Bit clock | Master clock needed as slave |
|---|---:|---:|
| 48 kHz, 2 slots | 3.072 MHz | 24.576 MHz |
| 48 kHz, 8 slots | 12.288 MHz | 98.304 MHz |
| 48 kHz, 16 slots | 24.576 MHz | 196.608 MHz, out of range |
| 192 kHz, 8 slots | 49.152 MHz | 393.216 MHz, out of range |

The 12.288 MHz clock of ASM-002 is therefore too slow for a slave at 48 kHz stereo with 32-bit slots. The vendor IP clocks its serial logic with the bit clock and does not have this limit, but it needs the clock and its inverted copy. Removing the limit here means a bit-clock domain for the slave path: new clocks, crossings, constraints and verification. It also contradicts DEC-005.

## 4. Comparison with the vendor databook (REF-001)

| Function | REF-001 | This IP |
|---|---|---|
| Units | Transmitter and receiver, one common role | Independent role, frame and start per unit |
| Data lines | Up to 4 stereo channels; 1 line in TDM | Up to 4 lines in every format |
| TDM | Up to 16 slots of fixed 32 clocks | Up to 32 slots of 8 to 32 clocks |
| Sample width | 12, 16, 20, 24, 32 | Any value from 8 to 32 |
| Clocks per left or right channel | 16, 24, 32, 64, 128, 256 | 8 to 32: **64, 128 and 256 missing** |
| Bit clock generation | External clock with gate and enable signals | Internal divider by an even number |
| Bit clock gating after the valid bits | Yes | **Missing** |
| Enable and flush per channel | Yes | **Missing** (whole unit only) |
| Transmit underrun | Sends zeros for the whole frame, resumes at the next frame | **Frame is aborted** |
| Interrupt outputs | One combined, or one per cause | **One combined only** |
| Word shorter than expected | Missing low bits padded with zeros | **Slave reports a sync error** when the external slot is shorter than programmed |
| DMA | Combined, or one handshake per channel | One per direction (DEC-002) |
| APB width | 8, 16, 32 | 32 (DEC-001) |
| On-demand start, hung clock, sync error, packing, auto restart | Not found in the chapters read | Yes |

## 5. What other devices add

| Function | Seen in |
|---|---|
| Master clock output for the codec | STM32 SAI [S2]; Microchip I2S, 16 to 1024 x fs [S3]; Nordic TDM [S4] |
| Mute on transmit (zeros or last value), silence detection on receive | STM32 SAI [S2] |
| Unused part of a slot released (Hi-Z) | STM32 SAI [S2] |
| Data alignment guaranteed after underrun or overrun | STM32 SAI [S2] |
| Mono: one sample sent in all slots | Espressif ESP32-P4 [S5] |
| Bit clock and FIFO counters, run-time rate tuning | Espressif ESP32-P4 [S5] |
| Internal loopback | Espressif ESP32-P4 [S5] |
| PDM, A-law and mu-law, S/PDIF, AC'97 | STM32 SAI and others; excluded here by DEC-004 |

## 6. Proposed features

Size: S = local change in one or two modules; M = several modules and new registers; L = new block or new clock domain. Sizes are engineering judgment, not synthesis results.

### 6.1 Group A: recommended for version 1.1

| ID | Feature | Benefit | Main RTL touched | Size |
|---|---|---|---|---|
| F-01 | Continuous framing: on underrun or overrun the bit clock and frame sync keep running, zeros (or the last sample) are sent, and data resumes at the next real frame boundary. Resolves BUG-001. | The codec stays locked; no click from a lost frame sync | `frame`, `txser`, `rxdes` | M |
| F-02 | Bus-safe output enable (resolves BUG-002), plus an option to release the padding bits of a slot | Safe shared TDM line | `txser`, `frame` | S |
| F-03 | Transmit mute at a frame boundary while the FIFO still drains; receive silence detector with a cause | Click-free mute without stopping the DMA | `txser`, `rxdes`, `irq`, `cfgsync` | M |
| F-04 | Mono: one word sent in all enabled slots; receive keeps the first enabled slot | Halves memory and DMA load for voice | `txser`, `rxdes`, `frame` | S |
| F-05 | Sign extension of right-aligned receive samples (today the upper bits are zero) | Removes a software step on every 16, 20 or 24-bit sample | `rxdes` | S |
| F-06 | Enable per data line | Unused lines need no dummy data | `regctl`, `txfifo`, `rxfifo`, `txser`, `rxdes` | M |
| F-07 | Internal loopback from transmit to receive | Self-test and driver bring-up without a codec | top, `rxdes`, `frame` | S |
| F-08 | Synchronous start of both units with one write | Fixed phase between playback and capture (echo cancellation) | `regctl`, `cfgsync`, `frame` | S |
| F-09 | Separate transmit and receive interrupt outputs beside the combined one | Two handlers or two cores | `irq`, top | S |

### 6.2 Group B: useful, depends on the product

| ID | Feature | Benefit | Size |
|---|---|---|---|
| F-10 | Codec master clock output, and a bit clock divider that also accepts odd or fractional ratios | More sample rates from one PLL. Example: 24-bit slots at 48 kHz need 2.304 MHz, which 12.288 MHz cannot give today. A fractional divider adds jitter of one master clock cycle. | M |
| F-11 | Frame and bit clock counters with an atomic snapshot | Drift measurement, audio and video synchronization | M |
| F-12 | Slave accepts a shorter external word and pads with zeros | Follows the I2S rule for a word-length mismatch | M |
| F-13 | Bit clock gating after the valid bits | Lower pad power; parity with REF-001 | S |
| F-14 | Channel length of 64, 128 and 256 clocks; active-high 50 percent frame sync for TDM | Parity with REF-001 | M |

### 6.3 Group C: not recommended now

| ID | Feature | Reason |
|---|---|---|
| F-15 | Slave path clocked by the bit clock | Size L and reopens DEC-005; needed only for the out-of-range rows of section 3 |
| F-16 | PDM microphone input | Size L (decimation filter); excluded by the owner in DEC-004; better as a separate IP |
| F-17 | A-law and mu-law, bit order, S/PDIF, AC'97 | Excluded by DEC-004; no new need found |
| F-18 | Left and right register pairs, DMA per channel, 8 and 16-bit APB | Contradict DEC-001, DEC-002 and DEC-013 |

## 7. Register impact

No existing register, field, offset or reset value needs to change.

| Need | Free space in the current map |
|---|---|
| Unit options (F-01 to F-05, F-07, F-12, F-13) | `i2s_tx_ctrl` and `i2s_rx_ctrl` bits 31:10 |
| New causes | Interrupt registers bits 31:8 |
| Unit registers (lines, silence, counters) | From 0x124 and 0x224 |
| Global registers (second capability, common start) | From 0x20 to 0xFC |

Every new option resets to the behavior of version 1.0, except the bug fixes that the owner approves. The minor version becomes 1, and each optional feature gets a build parameter and a capability bit, as DEC-009 requires.

## 8. Next step

1. The owner decides on BUG-001 to BUG-007 and selects features.
2. A modification plan (`rtl_ip_report.md`) lists the strategy, exact fields, affected files and tests for approval.
3. The verification environment is restored and the 1.0 baseline is run before the first RTL edit.

## 9. Sources and limits

- REF-001 is a proprietary databook supplied by the owner. It was used for behavior only; this report copies no text, figure or register map. Chapters 1, 2 and 6 were the focus, and chapters 3 to 5 were only scanned. The change-tracked copy was compared only partly.
- [S1] NXP UM11732 Rev. 3.0: https://www.nxp.com/docs/en/user-manual/UM11732.pdf
- [S2] ST training slides on the SAI (STM32F7): https://www.st.com/resource/en/product_training/STM32F7_Peripheral_SAI.pdf
- [S3] Microchip I2S overview, read as a search extract only: https://onlinedocs.microchip.com/oxy/GUID-51879300-6673-4E10-9215-46AA47325161-en-US-11/GUID-60A0E473-BAB6-4693-9B29-CA2F3986513C.html
- [S4] Nordic nRF54LM20A TDM, read as a search extract only (the page refused the fetch): https://docs.nordicsemi.com/bundle/ps_nrf54LM20A/page/tdm.html
- [S5] Espressif ESP32-P4 I2S driver guide, read in part: https://docs.espressif.com/projects/esp-idf/en/stable/esp32p4/api-reference/peripherals/i2s.html
- F-05, F-08 and F-09 have no external source beyond REF-001 for F-09; they are engineering proposals.
