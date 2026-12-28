# APB I2S 1.1: comparison with DW_apb_i2s and other commercial IP

| Item | Value |
|---|---|
| Date | 2026-12-27 |
| This IP | Version 1.1: `spec/VLSIT_APB_I2S_HDS.md`, `rtl/` |
| Reference | REF-001, DW_apb_i2s databook 1.14a, supplied by the user; used for behavior only |
| Method | Reading of documents, public product pages and RTL. Nothing was simulated for this comparison |
| Replaces | Sections 4 and 5 of `I2S_spec_rtl_review_and_feature_gap.md`, which describe version 1.0 |

## 1. Result

This IP is not a copy of DW_apb_i2s and is not register compatible with it. The main audio functions of DW_apb_i2s are present, most of them with a wider range. Seven items of DW_apb_i2s are missing or different (section 2, "No" and "Different").

## 2. DW_apb_i2s

| Function | DW_apb_i2s | This IP | Same? |
|---|---|---|---|
| Philips I2S, transmit and receive at once | Yes | Yes | Yes |
| Stereo channels per direction | 1 to 4 lines; 1 line with TDM | 1 to 4 lines, also with TDM | Yes, wider |
| Role | One role for the whole IP, controller, target or programmable | Role of each unit | Yes, wider |
| Sample width | 12, 16, 20, 24, 32 | Every value from 8 to 32 | Yes, wider |
| TDM | Up to 16 slots of 32 clocks, frame offset 0 or 1, slot enables | Up to 32 slots of 8 to 32 clocks, slot mask, one-clock offset in the presets, both positions in the custom format | Yes, wider |
| Clocks in half a frame | 16, 24, 32, 64, 128, 256 | 8 to 32 with 2 slots; 64, 128 and 256 with 4, 8 and 16 slots of 32 and a slot mask | Yes, by configuration. Read from `m_vlsit_i2s_frame.sv:532`; **no test** (TEST-053 of plan version 7) |
| FIFO depth | 2 to 256 for each channel | 2 to 256 for each line | Yes |
| FIFO threshold interrupts, overrun | Yes | Yes, and underrun, frame sync error, stopped clock, silence | Yes, wider |
| Enable and flush | Block and channel | Unit and line; a flush acts on the whole unit | Different: no flush of one line |
| DMA | Combined, or one handshake for each channel | One handshake for each direction | Different (DEC-002) |
| Sample registers | Left and right register of each channel | One data register for each direction | Different (DEC-013) |
| Interrupt outputs | One, or one for each cause; polarity selectable | One common and one for each unit; active high | Different |
| Bit clock | Comes from outside; gate and enable outputs | Made inside by an even divider | Different |
| Bit clock gating after the valid bits | Yes | No | **No** |
| APB data width | 8, 16 or 32 | 32 | **No** (DEC-001) |
| Vendor component ID registers | Yes | Version and capability registers | Different; not needed for another vendor |
| Output enable on a shared TDM line | Yes | Yes, also for the padding bits | Yes, wider |

Only in this IP, compared with the databook: left-justified, PCM short, PCM long and custom frame sync; shared clock between the units; common start; automatic restart; on-demand start; stopped-clock and frame sync checks; 16-bit packing; mute; mono; sign extension; silence detection; loopback; scan bypass of the reset synchronizers.

## 3. Other commercial IP and devices

"-" means that the public page does not state it, not that it is absent.

| Function | This IP | Synopsys I2S/TDM [C1] | CAST I2S-TDM [C2] | AMD PG308 [C3] | Microchip I2SMCC [C4] | NXP SAI (REF-008) | Espressif ESP32 [C5] |
|---|---|---|---|---|---|---|---|
| Control bus | APB4 | AMBA | APB or AXI4-Lite | AXI4-Lite | Internal | Internal | Internal |
| Streaming data port | **No** | - | AXI-Stream | AXI-Stream | No | No | No |
| I2S and left-justified | Yes | Yes | I2S; left-justified - | Yes | Yes | Yes | Yes |
| Right-justified | **Partly**, see below | Yes | - | Yes | Yes | By word position | - |
| Data offset in clocks | 0 or 1 | Programmable | - | - | - | Programmable | - |
| TDM slots | 32 | Yes | Yes | No | 32 | 32 | 16 |
| LSB first | **No** | Yes | - | - | - | Yes | Yes |
| Master clock output | **No** | - | - | - | Yes | Yes | Yes |
| Fractional bit clock divider | **No** | - | - | - | - | - | Yes |
| PDM, A-law and mu-law | **No** (DEC-004) | - | - | - | - | No | Yes |
| Channel to line mapping | **No** | - | Yes | Yes | - | - | - |
| AES channel status | **No** | - | - | Yes | AM824 | - | - |

Right-justified: 16-bit data in a 32-clock half frame can be made with left-justified, 4 slots of 16 clocks and a mask of slots 1 and 3 (from reading; no test). 20-bit and 24-bit data in a 32-clock half frame cannot.

## 4. Candidates for a later version

Nothing here is part of plan version 6 or 7.

| Rank | Function | Reason |
|---|---|---|
| 1 | Data offset of 0 to 31 clocks, which also gives right-justified for every width | Common in codecs, among them TI TLV320AIC3104; small change in `u_frame` |
| 2 | Master clock output and a divider for odd ratios | Many codecs need a master clock; today the SoC must supply it |
| 3 | LSB first | Offered by three of the six; small change in `u_txser` and `u_rxdes`; reopens DEC-004 |
| 4 | Bit clock gating after the valid bits | Parity with DW_apb_i2s; lower pad power |
| 5 | AXI-Stream data port | Useful only when the system has an audio stream fabric |

Not recommended: 8-bit and 16-bit APB, one DMA handshake for each channel, PDM and companding (DEC-001, DEC-002, DEC-004).

## 5. Sources

- REF-001 and REF-008 as in the specification.
- [C1] https://www.synopsys.com/designware-ip/soc-infrastructure-ip/amba/i2s-tdm-audio-controller.html (public page only; the datasheet needs a login)
- [C2] https://www.cast-inc.com/pdfs/cast_i2s-tdm-brief-asic.pdf
- [C3] https://docs.amd.com/r/en-US/pg308-i2s/Features
- [C4] https://onlinedocs.microchip.com/oxy/GUID-23E87D1E-D394-4999-8B0C-DC4246E39160-en-US-8/GUID-4A3FAD0E-214B-4C9F-8641-3DA6DB807194.html
- [C5] https://docs.espressif.com/projects/esp-idf/en/stable/esp32p4/api-reference/peripherals/i2s.html
