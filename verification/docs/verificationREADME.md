# APB I2S testbench and verification report

Design under test: `m_vlsit_apb_i2s_top` version 1.1 (`../../rtl`, filelist `../../rtl/filelist.f`). Specification: `../../spec/VLSIT_APB_I2S_HDS.md`.
The environment is in `../env`; all paths below are relative to that folder. Sections that name a date before 2026-12-23 describe version 1.0.
The testbench is derived from the specification (requirements, section 10.3, 11.4, 15) and from the standards (APB: Arm IHI 0024 issue D;
I2S: Philips bus specification 1996). The RTL was read only for port names, widths and parameters (R-023). Rules followed: R-022 to R-026,
R-033, R-034, R-047, R-048, R-088 to R-094 of the `vlsit-rtl-generator` skill.

## How to run

```sh
cd verification/env
make -f verificationMakefile quick      # metastability seeds 1, 2, 3 + synthesis branch (logs/cdc/)
make -f verificationMakefile regress    # quick + the configuration matrix (logs/matrix/) + TEST-036, summary in logs/summary.txt
make -f verificationMakefile illegal    # TEST-036 only
make -f verificationMakefile qual       # known answers for the verification models, without the design (logs/qual.log)
make -f verificationMakefile wf         # 21 waveform scenarios and the comparison with the figures (waveforms_sim/)
make -f verificationMakefile cov        # coverage build, three seeds, merged report (logs/coverage_report.md)
make -f verificationMakefile adi        # convert the I2S controller of Analog Devices for TEST-058 (needs GHDL and the five VHDL files)
make -f verificationMakefile mutants    # 76 injected-bug copies of the RTL, each with the test group of verificationmutants.txt (logs/mutants.txt)
```

Without `make`: `sh verificationregress.sh`, `sh verificationillegal.sh`, `sh verificationrun_wf.sh`, `sh verificationrun_mutants.sh`,
`sh verificationbuild.sh <name> [--group=<A..Q>] [--syn] [--cov] [--wave] [--rtl=<folder>] [-GPARAM=v]`. The environment variables `VERILATOR` and `PY` name the tools
(default: from PATH) and `I2S_OUT` the output folder (default: `verification/env`). The shell scripts need LF line ends.
One run of the executable: `$I2S_OUT/build/<name>/Vtb_i2s +TEST=<ALL|T001..|RND|FLOW> +SEED=<n> +N=<random iterations> +AFIFO_MSYNC_SEED=<n>
+AFIFO_MSYNC_EN=1 +RSTSYNC_MSYNC_SEED=<n>`; the last line of a log is `assertion failures: <n>, assertions never exercised: <m>` (a single group does not reach every assertion) and
the log carries `SIM-BRANCH: synthesis` or `SIM-BRANCH: metastable seed=<n>`. Simulator: Verilator 5.054 (`--binary --timing`).
The scripts build and run the test groups A to Q separately (`--group=<X>`), `PAR` of them at the same time (default 4); `GRPS="A B"` selects groups. A build
with all groups is one C++ file of 23 MB, whose compilation was stopped after 35 minutes. The builds stay in `build/` (about 160 MB each, 19 GB for the target regress) until `make -f verificationMakefile clean`.

## Files

| Path | Content |
|---|---|
| `legacy_tb/tb_i2s.sv` | top: clocks, DUT, APB requester, two serial devices, scoreboard, DMA checks, report |
| `legacy_tb/i2s_apb_chk.sv` | 22 APB protocol and register-access assertions (IHI0024D clauses) |
| `legacy_tb/i2s_dev.sv` | serial device model (master or slave, capture or source) with 8 serial assertions |
| `legacy_tb/i2s_scn.svh`, `legacy_tb/i2s_tests.svh`, `legacy_tb/i2s_feat.svh`, `legacy_tb/i2s_wf.svh` | scenario tasks, TEST-001 to TEST-023, the feature tests TEST-024 to TEST-049, the waveform scenarios |
| `legacy_tb/i2s_start.svh` | TEST-050, TEST-051 and TEST-059 (group N): start of a unit |
| `legacy_tb/i2s_fifo.svh` | TEST-052, TEST-063 and TEST-064 (group O): FIFO accesses at the smallest APB distance; underrun and overrun while a unit stops; recovery after a reset of one clock domain |
| `legacy_tb/i2s_devs.svh` | TEST-053 to TEST-058 (group P): the IP with models of real parts |
| `legacy_tb/i2s_models.svh` | TEST-060 to TEST-062 (group Q): DMA handshake, registers and interrupts, errors with flush and reset |
| `legacy_tb/i2s_reg_model.sv`, `i2s_dma_model.sv` | independent models MDL-08 and MDL-07, always on in every test; written from the specification without access to the RTL or the testbench |
| `legacy_tb/i2s_reg_tab.svh` | register table of MDL-08, made from `spec/I2S_CSR.json` by `legacy_tools/reg_tab.py` |
| `legacy_tb/tb_i2s_model_qual.sv`, `qual_literal.sv`, `qual_cases.svh`, `stream_maker.sv` | qualification of MDL-07 and MDL-08, without the design |
| `legacy_tb/dev_tlv320aic3104.sv`, `dev_pcm5102a.sv`, `dev_sph0645lm4h.sv` | models of a TI codec, a TI converter and a Knowles microphone, written from the datasheets; not models of the manufacturers |
| `legacy_tb/tb_dev_qual.sv` | qualification of the three device models with known and wrong patterns |
| `verificationadi.sh` | checks the hashes of the five `axi_i2s_adi` files and converts them with GHDL; the files are GPL-2.0 or ADI BSD and are not stored in this repository |
| `legacy_tb/i2s_lpbk_model.svh` | loopback predictor of TEST-033 |
| `legacy_tb/tb_i2s_dev_qual.sv` | qualification of the serial device model and of the predictor with known and wrong patterns |
| `../docs/model_register.json` | every interface of the IP and the model that judges it |
| `legacy_tools/` | `wf_tool.py` and `wf_report.py` (round 1 comparison), `wf_figures.py` with `wf_figures2.py`, `wf_spec_update.py`, `wf_report2.py` (redraw and index), `mutate.py`, `cov_report.py` |
| `$I2S_OUT/logs/...` | logs of a run; they are not stored in the repository |
| `$I2S_OUT/waveforms_sim/` | VCD files of the 21 waveforms |

## Assertions (48, with hits)

22 APB (`APB-01` to `APB-22`), 8 serial (`SER-01` to `SER-08`), 12 scoreboard (`SB-01` to `SB-12`) and 6 DMA (`DMA-01` to `DMA-06`).
A run fails when an assertion fails or never fires; assertions that a build cannot reach (absent unit or feature) are named in the code
(`ser_na`, `sb_na`, `dma_na`). The full table with the hit counts is printed at the end of every log, for example `logs/cdc/synthesis.log`.
`APB-19` is a recommendation of IHI0024D 3.4 (PSLVERR low outside the completion cycle) and is counted, not failed: 12 cycles per run.

## Tests

Focused tests of one function first, integrated flows last (R-048). 23 test groups and the random and integrated runs:
TEST-001 reset and capability; TEST-018 APB access (byte lanes, protection, error response); TEST-019 data registers; TEST-003/005 transmit
formats; TEST-004/005 receive formats and slave at ratio 8; TEST-006 widths, alignment, packing; TEST-007 lines and masks; TEST-008 mask change and
tri-state; TEST-009 underrun; TEST-010 overrun; TEST-011 watermark (with the boundary level); TEST-012 sync error and hung clock; TEST-013 dividers;
TEST-014 shared clock; TEST-015 on-demand; TEST-016 interrupts; TEST-017 DMA; TEST-020 resets and flush (busy while a flush is pending);
TEST-021 APB clock ratios; TEST-022 absent features; TEST-023 configuration of a running unit; TEST-RND constrained random (`+SEED`, `+N`);
FLOW-001 duplex stream with DMA and interrupts. One run of the full build executes 1457 checks.

Feature tests of version 1.1 (`i2s_feat.svh`; they fail on version 1.0 unless noted): TEST-024 frame grid after an error; TEST-025 slot order after
an error; TEST-026 line released on a shared bus; TEST-027 frame larger than the FIFO; TEST-028 mute; TEST-029 silence detector; TEST-030 mono;
TEST-031 sign extension; TEST-032 line enable; TEST-033 loopback; TEST-034 group start; TEST-035 interrupt outputs per unit; TEST-036 illegal
parameter sets (`verificationillegal.sh`); TEST-037 dead clock recovery (passes on version 1.0 too); TEST-040 enabled again
while stopping (BUG-010); TEST-041 reserved formats; TEST-042 missing frame sync; TEST-043 hung bit clock; TEST-044 disable and flush in the error state;
TEST-045 disable at every place of a frame (BUG-011); TEST-046 complete frame after an underrun or overrun (BUG-012);
TEST-047 slave with automatic restart, error inside a frame larger than the FIFO (group J);
TEST-048 resets in scan mode and TEST-049 level, DMA request and DMA single right after a transfer (group L);
TEST-050 slave enabled inside a running frame and TEST-051 start on a shared clock (group N, BUG-013);
TEST-059 slave start with a frame sync before or after the launch edge of the bit clock (group N, BUG-014);
TEST-052 FIFO accesses at the smallest APB distance (group O, DEC-035);
TEST-063 underrun and overrun in the last frame of a unit that is stopping (group O, BUG-019);
TEST-064 recovery after a reset of one clock domain, with the sequence of section 7.2 (group O, BUG-024).

Tests for the independent models (group Q): TEST-060 DMA handshake and level; TEST-061 random register accesses and interrupt causes; TEST-062
errors, flush, soft reset and line change in random order. A decision of MDL-07 or MDL-08 that is wrong prints `MODEL FAIL` and makes the run fail; the table at the end of a log gives the
right, wrong and "either value accepted" decisions of each check.

Tests with models of real parts (group P): TEST-053 codec TLV320AIC3104 as slave, I2S and left-justified; TEST-054 the same in DSP mode and two codecs on a TDM bus;
TEST-055 the same as clock master, with a sweep of the bit clock and a late frame sync (BUG-014); TEST-056 converter PCM5102A; TEST-057 two microphones
SPH0645LM4H-B on one line; TEST-058 I2S controller of Analog Devices as clock master, real RTL of another company. TEST-058 needs `ADI_I2S_V=<file made by verificationadi.sh>`;
without it the build has no controller and the test is skipped, which is not a pass. To run the suite on version 1.0, add
`+define+BASE_V10` and `--rtl=<folder of version 1.0>`.

## Seeds, branches and configurations (plan versions 9 and 10, 2026-12-30)

BUG-019 is corrected; the independent models MDL-07 and MDL-08 judge every run.

| Run | Groups A to O | Group P (models of real parts) | Group Q (tests for the independent models) |
|---|---|---|---|
| default build, metastability seeds 1, 2, 3 | PASS, 11,560 checks | PASS, 987 checks | PASS, 589 checks |
| default build, synthesis branch | PASS, 3,654 checks | PASS, 329 checks | PASS, 184 checks |
| `lines2` | PASS, 4,361 checks | PASS, 329 checks | PASS, 207 checks |
| `dual` | PASS, 6,250 checks | PASS, 329 checks | PASS, 205 checks |
| `off` | PASS, 3,202 checks | PASS, 326 checks | PASS, 192 checks |
| `mic` | PASS, 2,390 checks | no check: receiver without a clock master | PASS, 128 checks |
| `min` | PASS, 1,303 checks | PASS, 129 checks | PASS, 126 checks |
| `rxonly` | PASS, 1,767 checks | PASS, 30 checks | PASS, 130 checks |
| `txonly` | PASS, 1,771 checks | PASS, 24 checks | PASS, 92 checks |
| `sync3` | PASS, 3,654 checks | PASS, 309 checks | PASS, 194 checks |

Together 204 runs, 44,751 checks, 0 failed, 0 assertion failures, 0 wrong decisions of the models. TEST-036: 18 parameter sets, 0 failed.

TEST-064 (recovery after a reset of one clock domain, BUG-024) was added after this regression and ran apart in all ten builds: 6,687 checks, 0 failed.

Waveforms: [TEST-060](wf_test_060.svg), [TEST-061](wf_test_061.svg), [TEST-062](wf_test_062.svg), [TEST-063](wf_test_063.svg), [TEST-064](wf_test_064.svg). The review of the tests and waveforms by a hardware verification engineer (R-284) is open.

## Seeds, branches and configurations (plan version 8, 2026-12-28)

BUG-014 is corrected: P55-7 of TEST-055 and the new TEST-059 pass in every build. No check fails. BUG-015 (one frame sync error after a global soft reset with a shared clock) is a documented limitation, ASM-028 of the specification: N51-6 of TEST-051 accepts the sync cause only when the two reset events in the IP show that the slave was reset before the clock master.

| Run | Groups A to O | Group P (models of real parts) |
|---|---|---|
| default build, metastability seeds 1, 2, 3 | PASS, 11,227 checks | PASS, 987 checks |
| default build, synthesis branch | PASS, 3,543 checks | PASS, 329 checks |
| `lines2` | PASS, 4,250 checks | PASS, 329 checks |
| `dual` | PASS, 6,139 checks | PASS, 329 checks |
| `off` | PASS, 3,091 checks | PASS, 326 checks |
| `mic` | PASS, 2,364 checks | no check: receiver without a clock master |
| `min` | PASS, 1,282 checks | PASS, 129 checks |
| `rxonly` | PASS, 1,716 checks | PASS, 30 checks |
| `txonly` | PASS, 1,711 checks | PASS, 24 checks |
| `sync3` | PASS, 3,543 checks | PASS, 309 checks |

Together 192 runs, 41,658 checks, 0 failed, 0 assertion failures. TEST-036: 18 parameter sets, 0 failed. Before the correction TEST-059 fails 79 of its 144 checks in the default build.

TEST-059 prints lines with FIRST BIT for a slave transmitter whose first bit is late in a format without an early frame sync. This is the documented limit of section 7.1 of the specification and not a failure.

Group N was run a second time in every build, because the injected bug M53 was not caught in the first round: TEST-051 looked only at the sync error cause, which does not show a shift of exactly one bit. N51-8 now compares the words after the soft reset. The changed order of accesses in this test also showed BUG-015; the first round, without N51-8, had no failure in 41,478 checks, and the second had 4 in 41,562, all N51-6. After the decision on BUG-015 group N was run a third time in every build with the changed N51-6 and the new N51-9; these are the numbers of the table. The allowed case came at 2 places, both in `lines2`; the log prints each of them. The other groups do not contain the change.

Waveforms of the frame sync tests: [TEST-055, corrected](wf_test_055.svg), [TEST-059](wf_test_059.svg). The review of the tests and waveforms by a hardware verification engineer (R-284) is open.

## Seeds, branches and configurations (plan versions 6 and 7, 2026-12-27, before the correction of BUG-014)

State before plan version 8: the checks P55-7 of TEST-055 fail (BUG-014, frame sync later than one master clock cycle). Nothing else fails.

| Run | Groups A to O | Group P (models of real parts) |
|---|---|---|
| default build, metastability seeds 1, 2, 3 | PASS, 10,723 checks (45 runs) | 46 of 987 checks failed, all P55-7 |
| default build, synthesis branch | PASS, 3,375 checks (15 runs) | 14 of 329 failed, all P55-7 |
| `lines2` | PASS, 4,082 checks | 15 of 329 failed, all P55-7 |
| `dual` | PASS, 5,971 checks | 15 of 329 failed, all P55-7 |
| `off` | PASS, 2,935 checks | 14 of 326 failed, all P55-7 |
| `mic` | PASS, 2,292 checks | no check: receiver without a clock master |
| `min` | PASS, 1,258 checks | 8 of 129 failed, all P55-7 |
| `rxonly` | PASS, 1,644 checks | PASS, 30 checks (TEST-057) |
| `txonly` | PASS, 1,591 checks | PASS, 24 checks (TEST-056) |
| `sync3` | PASS, 3,375 checks | 14 of 309 failed, all P55-7 |

Together 192 runs, 40,038 checks, 126 failed, 0 assertion failures. TEST-036: 18 parameter sets, 0 failed. On the RTL before plan version 6, TEST-052 passes (150 checks) and group P fails the same 14 checks, so BUG-014 is older than this change.

Independent models: `verificationqual.sh` runs 12 known-answer checks for the older models and 23 for the three device models, 0 failed. The device models are written from the datasheets by the author of the tests; they are not models of the manufacturers. The controller of TEST-058 is real RTL of Analog Devices. Two gaps stay: LNK-06 (DMA handshake) and LNK-07 (interrupts, level and register values) have no separate model.

Waveforms of the new tests (`+TEST=T05x +SHORT +VCD=<file>`, build with `--wave`): [TEST-052](wf_test_052.svg), [TEST-053](wf_test_053.svg), [TEST-054](wf_test_054.svg), [TEST-056](wf_test_056.svg), [TEST-057](wf_test_057.svg), [TEST-058](wf_test_058.svg). The review of the tests and waveforms by a hardware verification engineer (R-284) is open.

## Seeds, branches and configurations (correction of BUG-013, plan version 5, 2026-12-26)

| Run | Result |
|---|---|
| default build, metastability seeds 1, 2, 3 | PASS, 10,273 checks, 0 failed, 0 assertion failures (42 runs) |
| default build, synthesis branch | PASS, 3,225 checks, 0 failed, 0 assertion failures (14 runs) |
| `lines2` | PASS, 3,932 checks, 0 failed, 0 assertion failures (14 runs) |
| `dual` | PASS, 5,821 checks, 0 failed, 0 assertion failures (14 runs) |
| `off` | PASS, 2,801 checks, 0 failed, 0 assertion failures (14 runs) |
| `mic` | PASS, 2,146 checks, 0 failed, 0 assertion failures (14 runs) |
| `min` | PASS, 1,116 checks, 0 failed, 0 assertion failures (14 runs) |
| `rxonly` | PASS, 1,498 checks, 0 failed, 0 assertion failures (14 runs) |
| `txonly` | PASS, 1,587 checks, 0 failed, 0 assertion failures (14 runs) |
| `sync3` | PASS, 3,225 checks, 0 failed, 0 assertion failures (14 runs) |

TEST-036: 18 parameter sets, 0 failed. Default build, seed 1: the old RTL fails 123 of 612 checks of group N (TEST-050, TEST-051) and 59 of 311 checks of group L (all in TEST-033); the corrected RTL fails none. TEST-050 and TEST-051 do nothing where the build has no unit or no clock master for them.

The first complete run had one failed run: build `dual` (4 lines, FIFO depth 64), group L, 3 checks L33-4 of TEST-033 at divider 1. The cause was the test, not the RTL. With auto restart off the transmitter stops when its FIFO is empty, and the receiver then correctly reports the missing frame sync (measured: 30 ns later); the test read the flag up to 100 master clock cycles after the last word and counted this as an error. In the default build the receive FIFO overflows first, which hid the mistake. L33-4 now counts a sync error only while the transmitter has not reported an empty FIFO. All builds, seeds and injected bugs of group L were run again with the corrected test; the other groups do not use it. An RTL copy with a false sync error at the end of each frame fails L33-4 in all 28 settings of both the default and the `dual` build, so the corrected check still works.

Independent models: `verificationqual.sh` runs 12 known-answer checks, 0 failed. `vlsit_model_check.py check ../docs/model_register.json --root ../..` reports two gaps: the DMA handshake (LNK-06) and the interrupts, level and register values (LNK-07) are judged by assertions and by expected values inside the tests, not by a separate model.

Waveforms: ![TEST-050](wf_test_050.svg)

![TEST-051](wf_test_051.svg)

`+TEST=T050 +SHORT +VCD=<file>` (build with `--wave`) repeats them. The review of the tests and waveforms by a hardware verification engineer (R-284) is open.

## Seeds, branches and configurations (scan control and 600 MHz APB clock, plan version 4, 2026-12-26)

| Run | Result |
|---|---|
| default build, metastability seeds 1, 2, 3 | PASS, 8,089 checks, 0 failed, 0 assertion failures (39 runs) |
| default build, synthesis branch | PASS, 2,497 checks, 0 failed, 0 assertion failures (13 runs) |
| `lines2` | PASS, 3,204 checks, 0 failed, 0 assertion failures (13 runs) |
| `dual` | PASS, 5,093 checks, 0 failed, 0 assertion failures (13 runs) |
| `off` | PASS, 2,189 checks, 0 failed, 0 assertion failures (13 runs) |
| `mic` | PASS, 1,906 checks, 0 failed, 0 assertion failures (13 runs) |
| `min` | PASS, 1,098 checks, 0 failed, 0 assertion failures (13 runs) |
| `rxonly` | PASS, 1,258 checks, 0 failed, 0 assertion failures (13 runs) |
| `txonly` | PASS, 1,371 checks, 0 failed, 0 assertion failures (13 runs) |
| `sync3` | PASS, 2,497 checks, 0 failed, 0 assertion failures (13 runs) |

TEST-036: 18 parameter sets, 0 failed. TEST-049 was made stronger after the first round of injected bugs (see below), so group L was run again in every build; the other groups were run before that change and do not contain the test.
In these runs TEST-049 was the last test of the suite, because TEST-033 failed with the receive clock and frame sync pins high (BUG-013). BUG-013 is corrected since plan version 5, and TEST-049 is back before TEST-033.

## Seeds, branches and configurations (version 1.1 with the correction of BUG-010, BUG-011 and BUG-012, 2026-12-25)

| Run | Result |
|---|---|
| default build, metastability seeds 1, 2, 3 | PASS, 7874 checks, 0 failed, 0 assertion failures (39 runs) |
| default build, synthesis branch | PASS, 2424 checks, 0 failed, 0 assertion failures (13 runs) |
| `lines2` | PASS, 3131 checks, 0 failed, 0 assertion failures (13 runs) |
| `dual` | PASS, 5020 checks, 0 failed, 0 assertion failures (13 runs) |
| `off` | PASS, 2116 checks, 0 failed, 0 assertion failures (13 runs) |
| `mic` | PASS, 1850 checks, 0 failed, 0 assertion failures (13 runs) |
| `min` | PASS, 1057 checks, 0 failed, 0 assertion failures (13 runs) |
| `rxonly` | PASS, 1253 checks, 0 failed, 0 assertion failures (13 runs) |
| `txonly` | PASS, 1342 checks, 0 failed, 0 assertion failures (13 runs) |
| `sync3` | PASS, 2424 checks, 0 failed, 0 assertion failures (13 runs) |

Groups A to M, built in 13 groups. Group J was run again in every build on 2026-12-26 with TEST-047, on the same RTL; TEST-047 needs a FIFO depth of 16 or less and 32 slots, so it does nothing in `dual`, `mic` and `min`. TEST-036: 18 parameter sets, 0 failed.

TEST-046 before the correction of BUG-012 (RTL with BUG-010 and BUG-011 corrected, default build, seeds 1, 2, 3): 19 of the 394 checks of group M fail on every seed, all in TEST-046. After it: 0 of 394.

Group M without TEST-046 before the correction of BUG-010 and BUG-011 (commit `91dfab2`, default build, seeds 1, 2, 3): 69, 65 and 69 of 332 checks fail, all in TEST-040 (BUG-010) and
TEST-045 (BUG-011). After it: 0 of 332 on every seed. Its first form, TEST-040 to TEST-044 with fewer cases, failed 14 of 160 checks on version 1.0, all in TEST-040; most
of them come from the restart outside the frame grid that version 1.1 corrected (BUG-001).

## Seeds, branches and configurations (version 1.0)

| Run | Result |
|---|---|
| full build, synthesis branch (`logs/cdc/synthesis.log`) | PASS, 0 failures, 0 assertions never exercised |
| full build, metastability model seeds 1, 2, 3 (`logs/cdc/metastable_seed*.log`) | PASS, PASS, PASS |
| matrix `lines2` (2 lines, depth 8), `dual` (4 lines, depth 64), `mic` (no TX, 4 lines), `min` (minimum build), `rxonly`, `txonly`, `sync3` (synchronizer depth 3) | PASS on every build (`logs/summary.txt`), each with 0 failures and 0 assertions never exercised |

`vlsit_sim_evidence.py check ../spec/VLSIT_APB_I2S_HDS.md waveforms_sim --logs logs/cdc`: 0 errors (17 warnings, one per DIFFERENT waveform).

## Waveform evidence

On 2026-12-27 WF-009, WF-011, WF-014, WF-016, WF-018 and WF-019 were redrawn: only the level rows changed, by one APB cycle (DEC-035).

Version 1.1: `verificationrun_wf.sh` simulates 21 scenarios and compares every figure of the specification with its simulated window: 21 of 21 match.
WF-006 and WF-009 were redrawn because the behavior changed, WF-018 to WF-021 are new, and the other 15 figures of version 1.0 matched without a change.
WF-008 and WF-016 were redrawn on 2026-12-24, because start and stop moved by a few cycles with the correction of BUG-010.
The correction of BUG-012 changes no figure. WF-010, WF-016, WF-018 and WF-019 were redrawn on 2026-12-26: only the rows of the FIFO level changed, because words of the serial side reach the level two APB cycles later (DEC-033).
The figures are drawn from the simulation, so the match shows that they follow the RTL; it is not an independent check. Version 1.0:

17 of 17 waveforms of section 10.3 are simulated (synthesis branch, one VCD per scenario, `run_wf.sh`). Round 1 compared the original figures with the
simulation: all 17 were DIFFERENT (`waveforms_sim/waveform_compare_round1.md`: the figures disagreed with the RTL by a cycle or a signal, were drawn at a
scale the IP cannot be configured to, or used helper signals). The designer asked to correct the figures according to the RTL, so the 17 figures of the
specification were redrawn from the simulated windows (`legacy_tools/wf_figures.py`, `legacy_tools/wf_spec_update.py`; the old figures are in
`../rtl/spec_original/figures_before_redraw`). The index `waveforms_sim/waveform_compare.md` therefore says MATCH for all 17 because the figure is the simulated
window; this is a statement that the figures follow the RTL, not an independent comparison. `vlsit_sim_evidence.py check` reports 0 errors and 0 warnings.
Behaviors that the figures now show and that the old figures did not: the register events one cycle before PREADY, PSLVERR held until the next SETUP (a known
deviation of the generated CSR, APB-19), the DMA request returning two cycles after the acknowledge falls, busy high while a flush is pending.

## Coverage

Plan versions 9 and 10, 2026-12-30, default build, seeds 1, 2, 3, groups A to Q: design RTL, a point reached in any instance: line 364 / 366 = 99.5 %, toggle 6829 / 7930 = 86.1 %. Line points that no test reaches: `m_vlsit_i2s_dmahs.sv:70` and `m_vlsit_i2s_frame.sv:685`. No target is set. The full table is [coverage_report_v1_1.md](coverage_report_v1_1.md).

Plan version 8, 2026-12-28, default build, seeds 1, 2, 3, groups A to P: design RTL, a point reached in any instance: line 364 / 366 = 99.5%, toggle 6573 / 7930 = 82.9%. Line points that no test reaches: the default branches `m_vlsit_i2s_dmahs.sv:70` and `m_vlsit_i2s_frame.sv:685`. No target is set. The full table is [coverage_report_v1_1.md](coverage_report_v1_1.md). The line counts below for plan versions 6 and 7 (424 points) are too high: the merged files came from two states of `m_vlsit_i2s_regctl.sv` with shifted line numbers, and shifted points were counted twice. All files of this run have one state of the RTL (366 points); the rate stays the same.

Plan versions 6 and 7, 2026-12-27, default build, seeds 1, 2, 3, groups A to P: design RTL, a point reached in any instance: line 422 / 424 = 99.5%, toggle 6575 / 7932 = 82.9%. Line points that no test reaches: the default branches `m_vlsit_i2s_dmahs.sv:70` and `m_vlsit_i2s_frame.sv:687`. No target is set. The full table is [coverage_report_v1_1.md](coverage_report_v1_1.md). A failed check does not lower the coverage: the lines of BUG-014 are reached and fail.

Plan version 5, 2026-12-26, default build, seeds 1, 2, 3, groups A to N: design RTL, a point reached in any instance: line (with branches) 349 / 351 = 99.4%, toggle 6475 / 7854 = 82.4%. Line points that no test reaches: `m_vlsit_i2s_dmahs.sv:70(l)`; `m_vlsit_i2s_frame.sv:687(l)`. No target is set. The full table is [coverage_report_v1_1.md](coverage_report_v1_1.md).

Plan version 4, 2026-12-26, default build, seeds 1, 2, 3, groups A to M: design RTL, a point reached in any instance: line (with branches) 349 / 351 = 99.4%, toggle 6471 / 7854 = 82.4%. Line points that no test reaches: `m_vlsit_i2s_dmahs.sv:70(l)`; `m_vlsit_i2s_frame.sv:685(l)`. No target is set. The text and table below are the state before plan version 4.

Version 1.1, default build, seeds 1, 2, 3, `N=40`, no target set: test groups A to M on the corrected RTL (39 runs, 0 failed checks,
2026-12-25). The full table is [coverage_report_v1_1.md](coverage_report_v1_1.md). Verilator counts branch points in the line column and
has no condition metric.

| Scope | Line (with branches) | Toggle | Before group M |
|---|---|---|---|
| Design RTL, point reached in any instance | 329 / 331 = 99.4 % | 6449 / 7976 = 80.9 % | 98.8 %, 80.4 % |
| Design RTL, every instance counted | 462 / 465 = 99.4 % | 7454 / 9372 = 79.5 % | 98.0 %, 78.6 % |
| Generated CSR | 160 / 160 = 100.0 % | 2829 / 4878 = 58.0 % | 100 %, 57.0 % |
| Reused library | 181 / 197 = 91.9 % | 4283 / 6620 = 64.7 % | 91.9 %, 64.7 % |

The only points of the design RTL that no test reaches are `m_vlsit_i2s_frame.sv:685` and `m_vlsit_i2s_dmahs.sv:70`, the default branches of two FSMs whose states are
all listed: they cannot be reached. Coverage shows that a line was executed, not that its behavior is correct: before the correction, TEST-040 reached the line with BUG-010 and failed (F-8).

The largest toggle gaps are the upper bits of wide values that the tests keep small: hung clock timeout, silence frame count, clock divider,
receive slot mask, watermark and level, register address. Code for more than one data line is not in the default build; the builds `lines2` and `dual` check it without coverage.

The functional coverage goals COV-001 to COV-007 of the specification are not measured: the testbench has no cover groups.

## Injected bugs (mutation, plan versions 9 to 11, 2026-12-30)

76 copies of the RTL with one bug each: 75 caught; M08 is not caught, as before (equivalent as long as the DMA controller follows the handshake). M63 to M74 belong to the independent models, M75 undoes the correction of BUG-019 and M76 breaks the recovery after a reset of one clock domain (TEST-064). The models MDL-07 and MDL-08 catch 65 of the first 75 bugs; M68 and M71 are caught by a model only.
M56 to M59 run a second time in a build with 4 lines and depth 64 (group O). M59 is not seen there, only in the default build.

## Injected bugs (mutation, plan version 8, 2026-12-28)

62 copies of the RTL with one bug each: 61 caught; M08 is not caught, as before (equivalent as long as the DMA controller follows the handshake). M61 and M62 are new and undo the two parts of the correction of BUG-014; TEST-059 fails 60 checks with each.
The first round missed M53. The bug still starts a unit 2 or 3 master clock cycles early in 281 of 960 starts, but the shift is one bit and the running check does not report it (ASM-014). N51-8 of TEST-051 now compares the words and catches it: 12 checks fail.

## Injected bugs (mutation, plan versions 6 and 7, 2026-12-27)

60 copies of the RTL with one bug each: 59 caught; M08 is not caught, as before (equivalent as long as the DMA controller follows the handshake). M47 and M48 were adapted to the lines that plan version 6 changed. M55 to M60 are new and belong to DEC-035: M55 reads without the empty check, M56 and M59 leave the access of the cycle out of the level, M57 and M58 leave the pending read out of the empty flag and of the watermark, M60 keeps an old line selection.
M57 and M59 run with group L, because only the DMA single signal shows a level that is one cycle late. M58 was not caught at first; TEST-052 now also reads at the moment at which the next word arrives (O52-10).

## Injected bugs (mutation, plan version 5, 2026-12-26)

54 copies of the RTL with one bug each: 53 caught; M08 is not caught, as before (equivalent as long as the DMA controller follows the handshake). M52, M53 and M54 each remove one of the three changes for BUG-013.
The first form of the tests missed M53. The change matters only when a clock master stays in ARM for less time than its frame sync delay: divider 1, `PARA_I2S_SYNC_DEPTH` = 3 and a global soft reset inside a frame. TEST-051 now contains this case (N51-6), and M53 is run with depth 3.

## Injected bugs (mutation, plan version 4, 2026-12-26)

51 copies of the RTL with one bug each: 50 caught. M47 to M51 are new: M47 and M48 make the FIFO level one cycle late, M49 lets the receive level go below 0, M50 and M51 remove the scan control of one reset.
The first round missed M47 and M48: TEST-049 looked at the status register and the DMA request, which cannot show a level that is one cycle late in a legal transfer. The DMA single signal can show it, so TEST-049 now checks it after the last word (REQ-FUNC-029). M08 is not caught; it is equivalent as long as the DMA controller follows the handshake.

## Injected bugs (mutation, version 1.1, 2026-12-25)

46 copies of the RTL with one bug each (`mutate.py list`), each run with the test group of its function: 45 caught. M43 to M46 each remove one part of the correction of BUG-012 (D2 to D5). M18 (a slave with automatic restart stops at an error inside a frame larger than the FIFO) is caught by TEST-047, 3 of 139 checks of group J fail: since the correction of BUG-012 the changed line acts on slaves only, and TEST-027 checks such a frame for a master only, so M18 was missed by all 13 groups until TEST-047 was added on 2026-12-26. M39 to M42 each remove one part of the correction of BUG-010 and BUG-011. M08 (DMA request raised while acknowledged) is not caught; it is equivalent as long as the DMA controller follows the handshake. The first round also missed M24, M18 in the group chosen for it, and M31: for M24 TEST-027 was extended by an error in the middle of a frame larger than the FIFO, M18 was caught by TEST-027 until the correction of BUG-012, and M31 needs more than one data line and is caught in the `lines2` build

## Injected bugs (mutation, version 1.0)

17 copies of the RTL with one bug each (`legacy_tools/mutate.py list`), the suite run once on each (`logs/mutants_round1.txt`, `logs/mutants_round2.txt`):

| Result | Bugs |
|---|---|
| caught in round 1 (11) | M01 I2S frame sync not early, M02 left-justified sync early, M03 status OR instead of AND, M04 overrun cause lost, M06 tri-state ignored, M07 divider off by one, M11 pack halves swapped, M12 alignment inverted, M13 sync error lost, M16 pin not the OR of the status, M17 full flag never set |
| not caught in round 1, test gap closed (5) | M09 and M10 watermark boundary, M14 hung timeout x128 instead of x256, M15 busy without the pending flush, M05 (the build failed once under load, then caught): boundary tests added to TEST-011, TEST-012, TEST-020; all four caught in round 2 |
| not caught (1) | M08 DMA request raised while the acknowledge is high: equivalent under the legal handshake, because the acknowledge only follows a request and the FSM is in the request state, not in IDLE, then; an illegal stimulus (acknowledge without request) would be needed |

Result: 16 of 17 caught, 1 equivalent.

## Findings

| ID | Finding | Analysis (R-026) | Status |
|---|---|---|---|
| F-1 | with `i_slverr_en` = 0 a partial-strobe write updates only the strobed lanes (`0xFFFF5678`), the specification said whole word | cause: the specification (old generator text); generator 3.6 REQ-ERR-004 states the lane write | specification corrected (DEC-021), test follows it |
| F-2 | synchronizer depth 3: a slave at ratio 8 receives data after the device sampling edge | cause: TBD-001 (minimum ratio versus depth); not a bug | test uses ratio 12 for depth > 2; limits decided on 2026-12-26 (DEC-031) |
| F-3 | two RTL defects found by the testbench: false frame sync error just after a window open, and a missed early frame sync edge before the window open tick | cause: RTL (`m_vlsit_i2s_frame.sv`, flop `reg_win_open_d`, `reg_act_seen`) | fixed, passes on 3 seeds |
| F-4 | APB-19 recommendation not met: PSLVERR stays high until the next SETUP (12 cycles per run) | cause: generated CSR (generator DEV-001) | recommendation only; figure WF-002 differs |
| F-5 | waveform figures differed from the RTL (see waveform evidence) | cause: figures | figures redrawn from the RTL on 2026-11-21 |
| F-6 | with the version 1.0 testbench, SER-01 fails in the `min` build at a slave clock ratio of 8 | cause: checker limit of 30 ns; the random synchronizer delay gives 30.5 ns, the data are sampled at 40 ns; the RTL behaves the same in version 1.0 | checker limit raised to 35 ns (half a master clock before the sampling edge); minimum ratio: DEC-031 |
| F-7 | the first frame of a master with divider 1, inverted bit clock and active-low frame sync is missed by a receiver | cause: RTL, the same on version 1.0 (BUG-009 of `rtl_ip_report.md`) | accepted limitation (user decision of 2026-12-23); TEST-033 compares this case from the second frame |
| F-8 | a unit that is disabled, enabled, disabled and enabled again within one frame runs with the configuration of the first of the two enables | cause: RTL, the same on version 1.0 (BUG-010 of `rtl_ip_report.md`) | corrected on 2026-12-24; TEST-040, M39 to M41 |
| F-9 | a master that is disabled during the last bit of a frame has already started the frame sync of the next frame and stops without sending that frame | cause: RTL (BUG-011 of `rtl_ip_report.md`), first seen with a probe | corrected on 2026-12-24; TEST-045, M42 |
| F-10 | a master without auto restart leaves its frame at once when an underrun or overrun occurs, so the last frame sync has no complete frame; first seen as one extra frame sync after an overrun at the frame boundary | cause: RTL (BUG-012 of `rtl_ip_report.md`), measured in 144 of 144 cases | corrected on 2026-12-25; TEST-046, M43 to M46 |
| F-11 | a slave starts one bit clock late when the frame sync of the clock master comes more than one master clock cycle after the bit clock edge; found with the codec model of TEST-055 | cause: RTL, also before plan version 6 (BUG-014) | corrected with plan version 8 (section 9.9 of `rtl_ip_report.md`); TEST-055, TEST-059, M61, M62 |
| F-12 | after a global soft reset with two units on a shared clock, a slave can report one frame sync error; it is in step again one frame later | cause: RTL, also before plan version 8 (BUG-015): the reset request crosses to each unit in its own synchronizer, so one unit can restart one cycle before the other | closed 2026-12-28: documented as limitation ASM-028 with a software sequence in step S14; N51-6 accepts only this case, N51-9 checks the sequence |
| F-13 | a slave without auto restart that is stopping sends old FIFO data after an underrun; the receiver stores words after an overrun; found by MDL-08 | cause: RTL (BUG-019) | corrected with plan version 10 (section 9.11 of `rtl_ip_report.md`); TEST-063, M75 |
| F-14 | the reset of one clock domain alone can set event causes although no event happened | cause: the toggles of the event crossings have two reset domains (BUG-024); the integration must reset both domains or use the sequence | sequence in section 7.2 of the specification; TEST-064, M76 |

## Not verified

The service-latency sweep of REQ-PERF-001 (the specification calls it TEST-023; the source uses this number for another test); formal proof; commercial CDC and
RDC tools (reviews with open tools are in `review/`); timing with the project library and after layout; simulation of the netlist with delays, with scan, or of
other builds than the default (`rtl_ip_report.md` section 9.12 has the runs that were made); the review of tests and waveforms by the engineer
(`review/r284_2026-12-30/`); coverage target (none set); a slave with a bit clock slower than the minimum ratio; I2S formats other than Philips have no standard
in the converted collection (only the specification text and the databook-derived rules).
