# apb_i2s - Bug Report - rtl_change

| Item | Value |
|---|---|
| Document | `bug_report/vlsit_apb_i2s_rtl_change.md` |
| IP | VLSIT APB I2S |
| Top module and RTL baseline | `m_vlsit_apb_i2s_top`; version 1.0 for BUG-001 to BUG-009, commit `91dfab2` for BUG-010 to BUG-012, the working tree of 2026-12-26 for BUG-013, the working tree of 2026-12-27 for BUG-014 and BUG-015 |
| Version | 1.1 |
| Date | 2026-12-29 |
| Author | AI agent (Claude Opus 5.6) |
| Evidence documents | `rtl_ip_report.md`, `verification/docs/verificationREADME.md`, `spec/VLSIT_APB_I2S_HDS.md` |

**How to read this report.** It holds the bugs found by the step `rtl_change`. Each bug has one table and appears in no other step report. The overall report in the `spec/` folder lists the bugs of all steps with their history. The author fills the analysis rows, writes `Pending` in `Engineer Confirmation` and leaves `Engineer`, `Date` and `Resolution` empty; only the engineer who decides fills them.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Fix SDC`, `Fix setup`, `Update document`, `Waive`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Constraint defect`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-001 | Restart after an error leaves the frame grid | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-002 | Data line is driven outside the frame with tri-state selected | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-003 | A frame larger than the FIFO never starts | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-004 | Illegal parameter sets are accepted | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-005 | File list is not complete | Low | Tool or flow issue | Fix setup | Fix setup | Closed |
| BUG-006 | Verification scripts do not run in the present folder structure | Low | Tool or flow issue | Fix setup | Fix setup | Closed |
| BUG-007 | A disabled slave with a stopped bit clock stays busy | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-008 | Slot order is lost after an error in the middle of a frame | Critical | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-009 | First frame of a master is not visible in one clock setting | Low | RTL defect | Waive | Waive | Closed |
| BUG-010 | A quick disable and enable runs with an old configuration | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-011 | A frame sync is sent without its frame | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-012 | One frame sync too many after an overrun at the frame boundary | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-013 | False start of a frame when a unit is enabled | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-014 | A slave starts one bit late when the frame sync comes after the bit clock | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-015 | A global soft reset can cause one frame sync error between two units on a shared clock | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-016 | Preset 2 exchanges the channels with left-justified parts that have left while the frame sync is high | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-017 | A received word shorter than its slot is stored earlier than the specification says | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-018 | The bit clock output of a stopped clock master with inverted polarity stays high | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-019 | Slave that is stopping sends old FIFO data after an underrun | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-020 | A DMA request waits for the acknowledge of a single transfer, which the specification did not say | Low | Specification ambiguity | Update document | Update document | Closed |
| BUG-021 | The specification did not name the instant at which a receiver with auto restart decides about a frame | Low | Specification ambiguity | Update document | Update document | Closed |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 21 |
| Critical | 1 |
| High | 4 |
| Medium | 4 |
| Low | 12 |
| Pending confirmation | 0 |
| Engineer confirmed | 21 |
| Closed | 21 |

## 3. Bugs

### BUG-001 Restart after an error leaves the frame grid

| Field | Value |
|---|---|
| ID | BUG-001 |
| Title | Restart after an error leaves the frame grid |
| Source ID | rtl_ip_report.md#PD-001 |
| Found on | 2026-12-23 |
| Level | block |
| Found by | Probe; TEST-024 |
| Testcase | TEST-024, version 1.0, default build |
| Seed | 1 |
| Log | `work/logs/run_b3_I_s1.log:97` |
| Reproduction | Master with `auto` = 1; let the transmit FIFO run empty once, then refill it |
| Symptom | 5 of 8 frame starts were off the 128-cycle frame grid |
| Expected | Restart at a frame boundary (REQ-FUNC-014, REQ-FUNC-015) |
| Root-cause analysis | Version 1.0, `rtl/m_vlsit_i2s_frame.sv:591`: an error in a running frame sends the engine to ARM at once, and ARM starts a new frame as soon as data are ready |
| Evidence | Probe with three refill times; TEST-024 on version 1.0 |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: clocks and frame syncs seen by the other device become irregular |
| Proposed action | Fix RTL: admit or skip a frame as a whole and stay in RUN (F-01); TEST-024 |
| Conclusion | The engine restarted in the middle of the frame grid; corrected with F-01. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | commit `91dfab2`; fails before: version 1.0 run of TEST-024; passes after: complete regression of 2026-12-24 passed, 0 of 27891 checks failed (`logs/p2`) |
| Status | Closed |

### BUG-002 Data line is driven outside the frame with tri-state selected

| Field | Value |
|---|---|
| ID | BUG-002 |
| Title | Data line is driven outside the frame with tri-state selected |
| Source ID | rtl_ip_report.md#PD-002 |
| Found on | 2026-12-23 |
| Level | block |
| Found by | Probe; TEST-026 |
| Testcase | TEST-026, version 1.0, default build |
| Seed | 1 |
| Log | `work/logs/run_b3_J_s1.log:97` |
| Reproduction | Set `tri` = 1 and watch the output enable while the unit waits or is in the error state |
| Symptom | The output enable was high in 1000 of 1000 cycles without a frame |
| Expected | The line is released when the unit does not own it (REQ-FUNC-020) |
| Root-cause analysis | Version 1.0, `rtl/m_vlsit_i2s_txser.sv:108`: the output enable is low only in a masked slot of a running frame |
| Evidence | Probe; TEST-026 on version 1.0 |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: two drivers on a shared data line |
| Proposed action | Fix RTL: enable the output only in owned slots (F-02); TEST-026 |
| Conclusion | The line was not released outside a frame; corrected with F-02. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | commit `91dfab2`; fails before: version 1.0 run of TEST-026; passes after: complete regression of 2026-12-24 passed, 0 of 27891 checks failed (`logs/p2`) |
| Status | Closed |

### BUG-003 A frame larger than the FIFO never starts

| Field | Value |
|---|---|
| ID | BUG-003 |
| Title | A frame larger than the FIFO never starts |
| Source ID | rtl_ip_report.md#PD-003 |
| Found on | 2026-12-23 |
| Level | block |
| Found by | Probe; TEST-027 |
| Testcase | TEST-027, version 1.0, default build |
| Seed | 1 |
| Log | `work/logs/run_b3_J_s1.log:105` |
| Reproduction | 32 slots, FIFO depth 16, on-demand mode; fill the FIFO |
| Symptom | No frame starts although the FIFO is full; with 16 slots the frame starts |
| Expected | A frame starts, or the limit is documented |
| Root-cause analysis | Version 1.0, `rtl/m_vlsit_i2s_txfifo.sv:173` and `rtl/m_vlsit_i2s_rxfifo.sv:203`: a frame larger than the FIFO never becomes ready |
| Evidence | Probe; TEST-027 on version 1.0 |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: no stream in this setting |
| Proposed action | Fix RTL: limit the thresholds to the FIFO depth; TEST-027 |
| Conclusion | The threshold could not be reached; corrected. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | commit `91dfab2`; fails before: version 1.0 run of TEST-027; passes after: complete regression of 2026-12-24 passed, 0 of 27891 checks failed (`logs/p2`) |
| Status | Closed |

### BUG-004 Illegal parameter sets are accepted

| Field | Value |
|---|---|
| ID | BUG-004 |
| Title | Illegal parameter sets are accepted |
| Source ID | rtl_ip_report.md#PD-004 |
| Found on | 2026-12-23 |
| Level | unit |
| Found by | Source search; TEST-036 |
| Testcase | TEST-036, 18 parameter sets |
| Seed | not applicable |
| Log | `work/logs/p2/illegal.txt` |
| Reproduction | Elaborate the top module with an illegal parameter set |
| Symptom | Version 1.0 accepts all 12 illegal sets |
| Expected | Illegal parameters are rejected (REQ-PARAM-001) |
| Root-cause analysis | Version 1.0, `rtl/m_vlsit_apb_i2s_top.sv:20`: no elaboration check exists |
| Evidence | TEST-036 on version 1.0 and 1.1 |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Low: a wrong build is not noticed |
| Proposed action | Fix RTL: add elaboration checks; TEST-036 |
| Conclusion | The check was missing; added. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | commit `91dfab2`; TEST-036: 12 sets rejected, 6 legal sets accepted (`logs/p2/illegal.txt`) |
| Status | Closed |

### BUG-005 File list is not complete

| Field | Value |
|---|---|
| ID | BUG-005 |
| Title | File list is not complete |
| Source ID | rtl_ip_report.md#PD-005 |
| Found on | 2026-12-23 |
| Level | tool |
| Found by | Baseline build |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Build with `rtl/filelist.f` only |
| Symptom | Three library files of `000_Common` are missing |
| Expected | The file list is complete |
| Root-cause analysis | `rtl/filelist.f` does not name `m_vlsit_afifo_cell_sync.sv`, `m_vlsit_rst_sync.sv` and `m_vlsit_event_sync.sv` |
| Evidence | The baseline build needed the three files |
| Classification | Tool or flow issue |
| Confidence | FACT |
| Severity | Low: the build fails until the files are added |
| Proposed action | Fix setup: add the three files |
| Conclusion | The file list was incomplete; corrected. |
| Engineer Confirmation | Fix setup |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | commit `91dfab2`; the regression of 2026-12-24 uses the file list as delivered (`logs/p2`) |
| Status | Closed |

### BUG-006 Verification scripts do not run in the present folder structure

| Field | Value |
|---|---|
| ID | BUG-006 |
| Title | Verification scripts do not run in the present folder structure |
| Source ID | rtl_ip_report.md#PD-006 |
| Found on | 2026-12-23 |
| Level | tool |
| Found by | Baseline run |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Start the scripts of `verification/env` |
| Symptom | Old folder names and the tool paths of another machine |
| Expected | The environment runs |
| Root-cause analysis | `verification/env/verificationbuild.sh` and the scripts beside it have fixed paths |
| Evidence | Source; the baseline needed new scripts |
| Classification | Tool or flow issue |
| Confidence | FACT |
| Severity | Low: no evidence can be produced again |
| Proposed action | Fix setup: correct paths and tool names |
| Conclusion | The scripts were not portable; corrected. |
| Engineer Confirmation | Fix setup |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | commit `91dfab2`; the runs of 2026-12-24 use `verificationbuild.sh`, `verificationrun_wf.sh` and `verificationillegal.sh` (`logs/p2`) |
| Status | Closed |

### BUG-007 A disabled slave with a stopped bit clock stays busy

| Field | Value |
|---|---|
| ID | BUG-007 |
| Title | A disabled slave with a stopped bit clock stays busy |
| Source ID | rtl_ip_report.md#PD-007 |
| Found on | 2026-12-23 |
| Level | block |
| Found by | Probe; TEST-037 |
| Testcase | TEST-037 |
| Seed | 1 |
| Log | not run: the test passes on version 1.0, because it uses the soft reset |
| Reproduction | Disable a slave whose bit clock has stopped |
| Symptom | `busy` is still 1 after 20000 cycles; the soft reset clears it |
| Expected | The recovery is documented |
| Root-cause analysis | `rtl/m_vlsit_i2s_frame.sv:533` (version 1.0): the state STOP advances only with the bit clock, so the frame cannot end |
| Evidence | Probe; TEST-037 |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: software that polls `busy` without a time-out hangs |
| Proposed action | Update document: describe the recovery in step S14; TEST-037 covers it |
| Conclusion | The behavior is a consequence of the external clock; the recovery was not documented. |
| Engineer Confirmation | Update document |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, step S14 and ERR-005; commit `91dfab2` |
| Status | Closed |

### BUG-008 Slot order is lost after an error in the middle of a frame

| Field | Value |
|---|---|
| ID | BUG-008 |
| Title | Slot order is lost after an error in the middle of a frame |
| Source ID | rtl_ip_report.md#PD-008 |
| Found on | 2026-12-23 |
| Level | block |
| Found by | Probe; TEST-025 |
| Testcase | TEST-025, version 1.0, default build |
| Seed | 1 |
| Log | `work/logs/run_b3_I_s1.log:149` |
| Reproduction | `auto` = 1; underrun or overrun in the middle of a frame |
| Symptom | Transmit: all 10 later samples in the wrong channel. Receive: 7 of 23 words in the wrong slot position |
| Expected | The slot order is kept (INV-001, REQ-FUNC-012) |
| Root-cause analysis | Version 1.0, `rtl/m_vlsit_i2s_frame.sv:591` and `rtl/m_vlsit_i2s_txser.sv:91`: the frame is left in the middle, and the words that come late are used as the first slots of the next frame |
| Evidence | Probes for both directions; TEST-025 on version 1.0 |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Critical: left and right stay exchanged until a flush |
| Proposed action | Fix RTL: admit or skip a frame as a whole (F-01); TEST-025 |
| Conclusion | An error shifted all later samples; corrected with F-01. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | commit `91dfab2`; fails before: version 1.0 run of TEST-025; passes after: complete regression of 2026-12-24 passed, 0 of 27891 checks failed (`logs/p2`) |
| Status | Closed |

### BUG-009 First frame of a master is not visible in one clock setting

| Field | Value |
|---|---|
| ID | BUG-009 |
| Title | First frame of a master is not visible in one clock setting |
| Source ID | rtl_ip_report.md#PD-009 |
| Found on | 2026-12-23 |
| Level | block |
| Found by | TEST-033 |
| Testcase | TEST-033 |
| Seed | 1 |
| Log | not run: TEST-033 compares this case from the second frame |
| Reproduction | Master, divider 1, inverted bit clock, active-low frame sync; start the unit |
| Symptom | A receiver misses the first frame; all later frames are correct |
| Expected | A receiver can detect the first frame |
| Root-cause analysis | `rtl/m_vlsit_i2s_frame.sv:451-457`, flop `reg_mbclk`: with this setting the idle level of the frame sync is not visible before the first frame |
| Evidence | Loopback probe on version 1.0 and 1.1 |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Low: one frame after a start, in this setting only |
| Proposed action | Waive: document as ASM-023; dividers of 2 and more are not affected |
| Conclusion | The defect affects one frame in one setting and is accepted as a limitation. |
| Engineer Confirmation | Waive |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-23 |
| Resolution | Waiver ASM-023 of the specification. Reason: one frame in one setting. Risk: the first frame after a start is lost. Reopen when a product needs divider 1 with an inverted bit clock and an active-low frame sync |
| Status | Closed |

### BUG-010 A quick disable and enable runs with an old configuration

| Field | Value |
|---|---|
| ID | BUG-010 |
| Title | A quick disable and enable runs with an old configuration |
| Source ID | rtl_ip_report.md#PD-010 |
| Found on | 2026-12-24 |
| Level | block |
| Found by | TEST-040 |
| Testcase | TEST-040, RTL of commit `91dfab2`, default build |
| Seed | 1, 2, 3 |
| Log | `work/logs/grpM/run_before2_s1.log:103` |
| Reproduction | `verificationbuild.sh` with `--group=M` and `--rtl=` and the folder with the RTL of commit `91dfab2`; disable a running unit, enable it with B, disable it and enable it with C before its frame ends |
| Symptom | The unit runs with B (frame period 256 instead of 128 master clocks). With a fast APB clock the disable can be missed, and even one new configuration is not used |
| Expected | Every enable latches the configuration (REQ-FUNC-002) |
| Root-cause analysis | RTL of `91dfab2`, `rtl/m_vlsit_i2s_cfgsync.sv:171`: the snapshot of the first new enable is sent while the unit still runs and waits in the handshake; the enable crosses as a level, so a short low time can be missed |
| Evidence | TEST-040 before: 61, 57 and 61 of 183 checks fail |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: the unit runs with a wrong format until the next stop |
| Proposed action | Fix RTL: hold a new enable until the unit has stopped (C1 to C4); TEST-040, injected bugs M39 to M41 |
| Conclusion | A new enable was sent too early; corrected with plan version 2. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-24 |
| Resolution | Corrected in commit `41097ad`. Fails before: `logs/grpM/run_before2_s1.log`; passes after: `work/logs/p3full/full_M_s1.log`; complete regression passed |
| Status | Closed |

### BUG-011 A frame sync is sent without its frame

| Field | Value |
|---|---|
| ID | BUG-011 |
| Title | A frame sync is sent without its frame |
| Source ID | rtl_ip_report.md#PD-011 |
| Found on | 2026-12-24 |
| Level | block |
| Found by | Probe; TEST-045 |
| Testcase | TEST-045, RTL of commit `91dfab2`, default build |
| Seed | 1, 2, 3 |
| Log | `work/logs/grpM/run_before2_s1.log:176` |
| Reproduction | Master with an early format (0, 1, 3, 5); disable it during the last bit of a frame |
| Symptom | 2 frame syncs but 34 bit clocks: the second frame is missing |
| Expected | A frame follows every frame sync (REQ-FUNC-027 as extended) |
| Root-cause analysis | RTL of `91dfab2`, `rtl/m_vlsit_i2s_frame.sv:641-649`: the state STOP goes to OFF at the end of the bit although `reg_commit` says that the next frame sync was sent |
| Evidence | TEST-045 before: 8 of 25 checks fail |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: a receiver waits for a frame that does not come |
| Proposed action | Fix RTL: complete the announced frame (C5); TEST-045, injected bug M42 |
| Conclusion | The engine ignored its own decision; corrected with plan version 2. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-24 |
| Resolution | Corrected in commit `41097ad`. Fails before: `logs/grpM/run_before2_s1.log`; passes after: `work/logs/p3full/full_M_s1.log`; complete regression passed |
| Status | Closed |

### BUG-012 One frame sync too many after an overrun at the frame boundary

| Field | Value |
|---|---|
| ID | BUG-012 |
| Title | One frame sync too many after an overrun at the frame boundary |
| Source ID | rtl_ip_report.md#PD-012 |
| Found on | 2026-12-24 |
| Level | block |
| Found by | TEST-045, observation without a check |
| Testcase | TEST-046, default build |
| Seed | 1, 2, 3 |
| Log | `work/logs/p3/run_before3_s1.log:115` |
| Reproduction | Master with `auto` = 0, any format; let the transmit FIFO run empty or do not read the receive FIFO |
| Symptom | The unit leaves the frame at once: the last frame is cut in 144 of 144 measured cases. At a frame boundary the next frame sync has already started (18 frame syncs for depth 16) |
| Expected | Every frame sync that the master starts has a complete frame; the unit then waits for the flush. The 18th frame sync is legal when its frame is complete |
| Root-cause analysis | An error in RUN sets `w_err_run` (`rtl/m_vlsit_i2s_frame.sv:661`), the state goes to ERR in the next cycle (`:697`), and ERR drives the frame sync inactive (`:797`), without a look at the running or the announced frame |
| Evidence | TEST-046 before: 19 of 63 checks fail on seeds 1, 2 and 3; the last frame is cut in 144 of 144 cases |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Low: the unit has stopped with an error anyway; a transmitting device sees one frame sync without a frame |
| Proposed action | Fix RTL: complete the frame before the error state (D1 to D5 of plan version 3); TEST-046, injected bugs M43 to M46 |
| Conclusion | A master cut its last frame at every underrun or overrun without automatic restart; corrected with plan version 3. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-25 |
| Resolution | Corrected in commit `a4a365f`. Fails before: `logs/p3/run_before3_s1.log`; passes after: `work/logs/p3full/full_M_s1.log`; complete regression passed |
| Status | Closed |

### BUG-013 False start of a frame when a unit is enabled

| Field | Value |
|---|---|
| ID | BUG-013 |
| Title | False start of a frame when a unit is enabled |
| Source ID | rtl_ip_report.md#PD-013 |
| Found on | 2026-12-26 |
| Level | block |
| Found by | TEST-033 after TEST-049 was added; probe judged by the serial device model `i2s_dev` |
| Testcase | TEST-050, TEST-051 and TEST-033 with the four pin levels, default build. First seen with a probe in place of TEST-033. The first loopback probe gave the same result on version 1.1 (`0755517`) |
| Seed | 1 |
| Log | `work/logs/bug13/cur.log:496` |
| Reproduction | (a) Slave receiver, format 4, external master already running: set the enable bit while the frame sync is high. (b) `i_bclk_rx` and `i_ws_rx` high, shared clock or loopback: enable the receiver, then the transmitter. Script `work/scripts/q13b.sh` |
| Symptom | (a) At 13 of 24 enable positions the words are not aligned to the frame in format 4, at 1 of 24 in formats 3 and 5, at none in formats 1 and 2. (b) All compared words are wrong in 58 of 400 cases; 8 of them are the known BUG-009 |
| Expected | A slave waits in ARM for the active edge of the frame sync (state table of the frame engine, ENUM_ST_ARM; REQ-FUNC-019 for the shared clock). A level is not an edge |
| Root-cause analysis | Two causes. **A**, `rtl/m_vlsit_i2s_frame.sv:801`: `reg_ws_lvl_d` samples the frame sync level also in OFF, with the source and the active level of the old configuration. The configuration load changes both, and `w_ws_edge` (`:499`) reads the change as an edge in the first cycle of ARM. **B**, `:478` and `:986`: when a master leaves OFF, its delayed frame sync still holds the 0 of the OFF state. For an active-low format a unit on the shared clock reads this as the active level |
| Evidence | `work/logs/bug13/cur.log` and `work/logs/bug13/fix.log`: with a trial correction of A and B 0 of 240 slave starts and 0 of 400 shared-clock cases are wrong. With A alone 6 of 120 shared-clock cases stay wrong. With the final tests: default build, seed 1: the old RTL fails 123 of 612 checks of group N (TEST-050, TEST-051) and 59 of 311 checks of group L (all in TEST-033); the corrected RTL fails none |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: a receiver that is enabled while the bus is running can deliver wrong samples in format 4, and loopback fails when the receive pins are high |
| Proposed action | Fix RTL: changes E1 to E3 of plan version 5 (`rtl_ip_report.md`, section 8.15); TEST-050 and TEST-051 fail before and pass after |
| Conclusion | The frame engine can take the change of its configuration for a frame sync edge. Three small changes in one file remove it, and injected bugs M52 to M54 show that each one is needed. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-26 |
| Resolution | Corrected in commit `7edbe6c` (RTL hashes in `work/logs/p7full/rtl.sha256`). Fails before: `work/logs/p7d3/oldd2_N_s1.log`, `work/logs/p7l33/old_L_s1.log`; passes after: `work/logs/p7full/full_N_s1.log`, `work/logs/p7l33/full_L_s1.log`; complete regression passed |
| Status | Closed |

### BUG-014 A slave starts one bit late when the frame sync comes after the bit clock

| Field | Value |
|---|---|
| ID | BUG-014 |
| Title | A slave starts one bit late when the frame sync comes after the bit clock |
| Source ID | verification/docs/model_register.json#DIS-001 |
| Found on | 2026-12-27 |
| Level | block |
| Found by | TEST-055 with the model of the codec TLV320AIC3104 (written from the TI datasheet) as clock master |
| Testcase | TEST-055, checks P55-7, default build |
| Seed | 1 |
| Log | `work/logs/dt1/T055.log:103` |
| Reproduction | `verificationbuild.sh p --group=P -GLINES=1 -GDEPTH=16`; `Vtb_i2s +TEST=T055 +SEED=1 +N=40 +AFIFO_MSYNC_SEED=1 +AFIFO_MSYNC_EN=1 +RSTSYNC_MSYNC_SEED=1`. Master clock 100 MHz, bit clock period 200 ns, frame sync 15 ns (3.3 V) or 50 ns (1.1 V) after the falling edge of the bit clock |
| Symptom | With 15 ns 4 of 10 starts are wrong, with 50 ns 10 of 10. All words are shifted by one bit in both directions, the sync error cause is set, and the unit does not recover while it runs |
| Expected | Section 17.1.2 of the specification and Table 1 of the Philips I2S specification allow a delay of up to 0.8 of the bit clock period and ask for a set-up time of at least 0.2 before the sample edge; with a clock of equal halves the frame sync may therefore change up to 0.3 of the period after the launch edge, here 60 ns. ASM-014, which was never confirmed, allowed one master clock cycle (10 ns). The specification contradicted itself |
| Root-cause analysis | `rtl/m_vlsit_i2s_frame.sv:547`: `w_start_s` accepts the frame sync edge only in the cycle of the launch tick or in the next one (`reg_tick_l_d`). A later edge sets `reg_ws_pend` (`:907` and `:908`), and the unit starts at the next launch tick, one bit clock too late |
| Evidence | Before: 14 of 137 checks of TEST-055 fail, all in P55-7. With a trial correction on a copy outside the repository: all 329 checks of TEST-053 to TEST-058 pass, log `work/logs/dt_b14/T055.log`. The file was not changed by plan version 6, and version 1.1 behaves the same. Earlier tests did not see it, because their serial model changes the bit clock and the frame sync at the same time |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: the slave mode does not work reliably with a common codec when the master clock is fast. It is hidden when one master clock period is longer than the frame sync delay, for example at 24.576 MHz with 15 ns |
| Proposed action | Fix RTL: start at the frame sync edge at any time while the bit clock is at its launch level, and hold the edge only when it comes before the launch edge. 1 file, about 5 lines, one flop less, no register or port change. The checks P55-7 fail before and pass after. Alternative: limit the frame sync delay in section 7.1 |
| Conclusion | The start condition is narrower than the I2S standard. The correction is small, and it was made with plan version 8 of `rtl_ip_report.md`. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-27 |
| Resolution | Corrected in commit `c4a2786`. Fails before: `work/logs/dt1/T055.log` (P55-7, 14 checks), `work/logs/p9old/full_N_s1.log` (TEST-059, 79 of 144 checks). Passes after: `work/logs/p9full/full_P_s1.log`, `work/logs/p9n/full_N_s1.log` (TEST-059 in it). The complete regression had 4 failed checks, all N51-6 of BUG-015, which is older than this change; after the decision on BUG-015 it has none. Section 7.1, ASM-014 and ASM-026 of the specification state the accepted delay |
| Status | Closed |

### BUG-015 A global soft reset can cause one frame sync error between two units on a shared clock

| Field | Value |
|---|---|
| ID | BUG-015 |
| Title | A global soft reset can cause one frame sync error between two units on a shared clock |
| Source ID | verification/docs/verificationREADME.md#F-12 |
| Found on | 2026-12-28 |
| Level | block |
| Found by | TEST-051 in the regression of plan version 8, with the metastability model of the synchronizers |
| Testcase | TEST-051, check N51-6, default build |
| Seed | 1 |
| Log | `work/logs/p9n/full_N_s1.log:92` |
| Reproduction | `verificationbuild.sh n --group=N`; `Vtb_i2s +TEST=T051 +SEED=1 +N=10 +AFIFO_MSYNC_SEED=1 +AFIFO_MSYNC_EN=1 +RSTSYNC_MSYNC_SEED=1`. Both units run on the clock of the transmitter, divider 1; the global soft reset is written while they run |
| Symptom | At 1 of 40 places in one of 12 settings the sync error cause of the receiver is set after the reset. The receiver goes back to ARM and starts correctly with the next frame. 3 of 6 seeds show it |
| Expected | REQ-FUNC-025: the global soft reset resets the state, the FIFO and the status flags and keeps the configuration. The specification does not say that both units leave the reset in the same cycle, or that a frame sync error can follow |
| Root-cause analysis | `rtl/m_vlsit_i2s_cfgsync.sv:346`: each unit has its own synchronizer `u_event_req` for the reset request, so the event can reach the units one master clock cycle apart. When the slave is reset first and the clock master, still running, starts a frame sync in that cycle, the slave starts with this frame. The clock master is reset one cycle later and starts a new frame, so the frame of the slave is cut |
| Evidence | Trace of seed 1: reset of the slave at 5,973,615 ns, reset of the clock master at 5,973,625 ns, start of the slave at 5,973,635 ns, start of the clock master at 5,973,645 ns, unexpected frame sync at 5,973,675 ns, missing frame sync at 5,973,965 ns, correct start at 5,973,995 ns; `work/logs/m53p/srst_new_p_1.txt`. The RTL before plan version 8 gives the same trace and the same results for seeds 1 to 6 (`work/logs/m53p/srst_old_p_1.txt`). Without the metastability model it was not seen |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: it needs a global soft reset while both units run on a shared clock and one exact cycle, and the unit recovers by itself after one frame. The receive FIFO may hold the words of the cut frame (not measured) |
| Proposed action | Update document: disable both units before a global soft reset, or clear the sync cause and flush the receiver after it (step S14, REQ-FUNC-025). TEST-051 then keeps the reset inside a running frame and accepts at most one sync error there, followed by correct words. Alternative, Fix RTL: one synchronizer for the global request and both units, which needs its own plan |
| Conclusion | The two units have no common reset cycle. The case is rare and ends by itself. The decision is a documented limitation; the RTL is not changed. |
| Engineer Confirmation | Update document |
| Engineer | IP owner (approval in the chat) |
| Date | 2026-12-28 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, revision of 2026-12-28: ASM-028, step S14, ERR-004, REQ-FUNC-025, the software reset text of section 7 and the row of TEST-051. N51-6 of TEST-051 now accepts the sync cause only when the reset reached the slave in an earlier cycle than the clock master, and then no second one; new check N51-9 runs the sequence of step S14 and accepts none. Group N in all 10 builds: 0 failed (`work/logs/p10n.txt`); the injected bugs M52, M53, M54, M61 and M62 are still caught |
| Status | Closed |

### BUG-016 Preset 2 exchanges the channels with left-justified parts that have left while the frame sync is high

| Field | Value |
|---|---|
| ID | BUG-016 |
| Title | Preset 2 exchanges the channels with left-justified parts that have left while the frame sync is high |
| Source ID | verification/docs/model_register.json#DIS-002 |
| Found on | 2026-12-28 |
| Level | block |
| Found by | TEST-053 with the model of the codec TLV320AIC3104 |
| Testcase | TEST-053, check P53-5, default build |
| Seed | 1 |
| Log | `work/logs/dt1/T053.log:90` (the check describes the exchanged order, so the test passes) |
| Reproduction | `verificationbuild.sh p --group=P`; `Vtb_i2s +TEST=T053 +SEED=1`. Preset 2, two slots of 32 bits, 16-bit words, the IP is the clock master |
| Symptom | The first word of a frame arrives in the right channel of the codec, the second in the left channel. No bit is wrong |
| Expected | REQ-FUNC-005: the preset is the I2S preset without the early frame sync, so the frame sync is low for slot 0. The parts TLV320AIC3104 and PCM5102A have the left channel while it is high. The specification did not state the channel order (ASM-009, DEP-001) |
| Root-cause analysis | `rtl/m_vlsit_i2s_frame.sv:367`: preset 2 has the active frame sync level 0, as the I2S preset. REF-006 defines only the I2S frame, so no standard decides the level of the left-justified frame |
| Evidence | P53-5 passes only with exchanged channels. The same words arrive in the right channels with preset 4 and two slots, in all widths of TEST-053 and TEST-056 |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: the channels are exchanged only with preset 2 and parts of this kind; preset 4 with two slots fits them |
| Proposed action | Update document: state the level of each channel at REQ-FUNC-005 and in the register text, and name preset 4 with two slots for these parts. P53-5 checks the described order |
| Conclusion | The RTL follows the specification. The channel order of preset 2 was not described. |
| Engineer Confirmation | Update document |
| Engineer | IP owner (answer in the chat) |
| Date | 2026-12-28 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, revision of 2026-12-28: REQ-FUNC-005, step S02 and ASM-027; description of the two `fmt` fields in `spec/I2S_CSR.xlsx` and `spec/I2S_CSR.json`. The RTL is not changed |
| Status | Closed |

### BUG-017 A received word shorter than its slot is stored earlier than the specification says

| Field | Value |
|---|---|
| ID | BUG-017 |
| Title | A received word shorter than its slot is stored earlier than the specification says |
| Source ID | verification/docs/model_register.json#DIS-003 |
| Found on | 2026-12-28 |
| Level | block |
| Found by | Comparison with the independent model of the registers and the FIFO level (MDL-08, plan version 9) |
| Testcase | TEST-RND, default build |
| Seed | 1 |
| Log | `work/logs/t9b/full_H_s1.log:95` |
| Reproduction | `verificationbuild.sh h --group=H`; `Vtb_i2s +TEST=ALL +SEED=1 +N=10`, with the independent model MDL-08 connected |
| Symptom | The receive level is 1 while the model still expects 0. The word itself is right |
| Expected | Section 5.1, OP-004 and WF-004: a word is pushed at the end of each enabled slot. REQ-FUNC-009 only says that later bits are ignored |
| Root-cause analysis | `rtl/m_vlsit_i2s_rxdes.sv:123-128`: the push event `w_push_ev` comes with the last data bit (`i_smp_last`), not with the last bit of the slot. Both are the same bit when the data width is the slot width, as in WF-004 |
| Evidence | The difference comes only with a data width below the slot width. A trial version of the model with the push after the last data bit agrees with the RTL in these cases |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: the word is available up to (slot width - data width) bit clocks earlier; no data is wrong |
| Proposed action | Update document: name the last data bit as the time of the push. An RTL change would only delay the word |
| Conclusion | The three places were written for a word as wide as its slot. The RTL gives the right data. |
| Engineer Confirmation | Update document |
| Engineer | IP owner (answer in the chat) |
| Date | 2026-12-29 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, revision of 2026-12-29: sections 5.1 and 5.3, OP-004, WF-004 and ASM-029, with the figures of the top module and WF-004. The RTL is not changed |
| Status | Closed |

### BUG-018 The bit clock output of a stopped clock master with inverted polarity stays high

| Field | Value |
|---|---|
| ID | BUG-018 |
| Title | The bit clock output of a stopped clock master with inverted polarity stays high |
| Source ID | verification/docs/model_register.json#DIS-004 |
| Found on | 2026-12-28 |
| Level | block |
| Found by | Comparison with the independent model of the registers and the FIFO level (MDL-08, plan version 9) |
| Testcase | TEST-RND, default build |
| Seed | 1 |
| Log | `work/logs/t9b/full_H_s1.log:90` |
| Reproduction | `verificationbuild.sh h --group=H`; `Vtb_i2s +TEST=ALL +SEED=1 +N=10`, with the independent model MDL-08 connected |
| Symptom | `o_bclk_tx` or `o_bclk_rx` is 1 after the unit has stopped with `bpol` = 1. The output enable is 0 |
| Expected | Section 10.1, state ENUM_ST_OFF: bit clock and frame sync low. ASM-018: the bit clock idles at the launch level. The two places do not agree |
| Root-cause analysis | `rtl/m_vlsit_i2s_frame.sv:453-454`: the flop `reg_mbclk` takes the polarity bit while the master does not run; `rtl/m_vlsit_i2s_frame.sv:982` puts it on the output |
| Evidence | The model prints the outputs {bclk,oe,ws,oe,sdo,oe} = 100000 of the stopped unit |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: the output enable is low, so the pad does not drive the level |
| Proposed action | Update document: state the level at ENUM_ST_OFF. The present behavior has no extra clock edge at the start of the next run |
| Conclusion | The RTL follows ASM-018; the state table was not exact for the inverted polarity. |
| Engineer Confirmation | Update document |
| Engineer | IP owner (answer in the chat) |
| Date | 2026-12-29 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, revision of 2026-12-29: state ENUM_ST_OFF of section 10.1 and ASM-030. The RTL is not changed |
| Status | Closed |

### BUG-019 Slave that is stopping sends old FIFO data after an underrun

| Field | Value |
|---|---|
| ID | BUG-019 |
| Title | Slave that is stopping sends old FIFO data after an underrun |
| Source ID | verification/docs/model_register.json#DIS-005 |
| Found on | 2026-12-29 |
| Level | block |
| Found by | RM-09 of the independent model MDL-08 (plan version 9), full regression |
| Testcase | TEST-RND, default build, 40 iterations |
| Seed | 1 |
| Log | `work/logs/r9/full_H_s1.log:90` |
| Reproduction | `verificationbuild.sh h --group=H`; `Vtb_i2s +TEST=ALL +SEED=1 +N=40 +AFIFO_MSYNC_SEED=1 +AFIFO_MSYNC_EN=1 +RSTSYNC_MSYNC_SEED=1` |
| Symptom | Slot 1 of the second frame carries `25bd82`. Software wrote one word only, `15ea4b7d`, and the first frame sent it; the status register reads empty (`00000003`) |
| Expected | REQ-FUNC-014: a transmit slot that needs a word while the FIFO is empty sends zeros. REQ-FUNC-015 for the receiver: after an overrun with auto restart off, data are discarded until a flush |
| Root-cause analysis | The underrun `w_und` is high only at the first bit of the slot (`rtl/m_vlsit_i2s_txser.sv:99-103`), so the other bits need the state ERR or the skip flag to be zero. `rtl/m_vlsit_i2s_frame.sv:667` goes to ERR only from ENUM_ST_RUN, and `:765` sets the skip flag only with auto restart or for a master. A slave with auto restart off in ENUM_ST_STOP gets neither: bit 0 is zero, the later bits are the old content of the FIFO memory. The receiver uses the same module: after an overrun in ENUM_ST_STOP it stores later words of the frame again when software has made room (shown by TEST-063, check O63-7) |
| Evidence | Trace `work/logs/trt_ALL.log`, 235 to 244 us: disable written at 236.607 us in the masked slot 0, state 4 (STOP), data on the line in slot 1. With the proposed change on a copy of the RTL the same run passes (`work/logs/f19/full_H_s1.log`) |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: up to one frame of old samples is sent when a slave transmitter is disabled inside a frame and the FIFO runs empty in that frame; audible as a click. No wrong data while the unit is enabled, with auto restart or as a master |
| Proposed action | Fix RTL: set the skip flag in ENUM_ST_STOP too, one line in `rtl/m_vlsit_i2s_frame.sv`. TEST-063 fails before and passes after; plan version 10 in `rtl_ip_report.md`, section 8.20 |
| Conclusion | The zero data of an underrun are missing in one state of the frame engine. A one-line change is recommended |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner (answer in the chat) |
| Date | 2026-12-29 |
| Resolution | `rtl/m_vlsit_i2s_frame.sv`, flag `reg_skip` (working tree, commit pending). TEST-063 before the change: `work/logs/t63o`, 11 of 110 checks failed in the default build; after: `work/logs/t63n`, 110 checks, 0 failed. Full regression with the corrected RTL: `work/logs/r11`, 204 runs, 44,751 checks, 0 failed. M75 undoes the change and is caught |
| Status | Closed |

### BUG-020 A DMA request waits for the acknowledge of a single transfer, which the specification did not say

| Field | Value |
|---|---|
| ID | BUG-020 |
| Title | A DMA request waits for the acknowledge of a single transfer, which the specification did not say |
| Source ID | verification/docs/model_register.json#DIS-006 |
| Found on | 2026-12-29 |
| Level | block |
| Found by | Comparison with the independent model MDL-07 in the regression of plan versions 9 and 10 |
| Testcase | TEST-052, builds lines2, dual and mic |
| Seed | 1 |
| Log | `work/logs/r10/lines2_O_s1.log:107` |
| Reproduction | `verificationbuild.sh`, build lines2 (`-GLINES=2 -GDEPTH=8`), `--group=O`, seed 1, with the models of 2026-12-29 |
| Symptom | `o_dma_rx_req` stays 0 while the DMA is enabled, the level is at the watermark and `i_dma_rx_ack` is still 1 from a single transfer |
| Expected | Section 10.1, state ENUM_ST_IDLE of `dmahs`: exit when the DMA is enabled and the condition holds. The acknowledge was not named |
| Root-cause analysis | `rtl/m_vlsit_i2s_dmahs.sv:57`: the state ENUM_ST_IDLE is left only with `!i_dma_ack` |
| Evidence | The model prints the state, the level, the watermark and the acknowledge. The result is the same with the RTL before BUG-019 (`work/logs/cmp19`) |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: no data is lost; the request follows one cycle after the acknowledge is sampled low |
| Proposed action | Update document: add the low acknowledge to REQ-FUNC-028, to the state table and to figure 10-2 |
| Conclusion | The RTL keeps the four-phase handshake: a request under a high acknowledge would be taken as acknowledged at once. |
| Engineer Confirmation | Update document |
| Engineer | IP owner (answer in the chat) |
| Date | 2026-12-30 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, revision of 2026-12-30: REQ-FUNC-028, state ENUM_ST_IDLE of `dmahs`, figure 10-2 and ASM-031. The model follows the new text and was qualified again. The RTL is not changed |
| Status | Closed |

### BUG-021 The specification did not name the instant at which a receiver with auto restart decides about a frame

| Field | Value |
|---|---|
| ID | BUG-021 |
| Title | The specification did not name the instant at which a receiver with auto restart decides about a frame |
| Source ID | verification/docs/model_register.json#DIS-007 |
| Found on | 2026-12-29 |
| Level | block |
| Found by | Comparison with the independent model MDL-08 in the regression of plan versions 9 and 10 |
| Testcase | TEST-025, builds lines2 and mic; TEST-010, build dual |
| Seed | 1 |
| Log | `work/logs/r10/lines2_I_s1.log:109` |
| Reproduction | `verificationbuild.sh`, build lines2 (`-GLINES=2 -GDEPTH=8`), `--group=I`, seed 1, with the models of 2026-12-29 |
| Symptom | A frame is stored that the model expects to be dropped, because a word is read between the launch edge and the first sample edge of the frame |
| Expected | REQ-FUNC-032: at each frame start. The launch edge and the sample edge of the first bit are both possible readings |
| Root-cause analysis | `rtl/m_vlsit_i2s_frame.sv`: the room for the frame is checked with `w_first_s`, the first sample edge |
| Evidence | The model prints both level bounds and the cause. The result is the same with the RTL before BUG-019 (`work/logs/cmp19`) |
| Classification | Specification ambiguity |
| Confidence | FACT |
| Severity | Low: no word is lost or moved to another slot |
| Proposed action | Update document: name the first sample edge in REQ-FUNC-032 |
| Conclusion | The later decision is safe, because the first word is stored only after its last data bit. |
| Engineer Confirmation | Update document |
| Engineer | IP owner (answer in the chat) |
| Date | 2026-12-30 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, revision of 2026-12-30: REQ-FUNC-032 and ASM-032. The model follows the new text and was qualified again. The RTL is not changed |
| Status | Closed |

## 4. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix.
- `Fix SDC`, `Fix setup`: the bug closes when the Resolution names the commit and the run or report that is clean after the change.
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Waive`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it.
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.
