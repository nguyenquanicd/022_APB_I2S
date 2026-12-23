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
make -f verificationMakefile wf         # 21 waveform scenarios and the comparison with the figures (waveforms_sim/)
make -f verificationMakefile cov        # coverage build, three seeds, merged report (logs/coverage_report.md)
make -f verificationMakefile mutants    # 38 injected-bug copies of the RTL, each with the test group of verificationmutants.txt (logs/mutants.txt)
```

Without `make`: `sh verificationregress.sh`, `sh verificationillegal.sh`, `sh verificationrun_wf.sh`, `sh verificationrun_mutants.sh`,
`sh verificationbuild.sh <name> [--group=<A..L>] [--syn] [--cov] [--wave] [--rtl=<folder>] [-GPARAM=v]`. The environment variables `VERILATOR` and `PY` name the tools
(default: from PATH) and `I2S_OUT` the output folder (default: `verification/env`). The shell scripts need LF line ends.
One run of the executable: `$I2S_OUT/build/<name>/Vtb_i2s +TEST=<ALL|T001..|RND|FLOW> +SEED=<n> +N=<random iterations> +AFIFO_MSYNC_SEED=<n>
+AFIFO_MSYNC_EN=1 +RSTSYNC_MSYNC_SEED=<n>`; the last line of a log is `assertion failures: <n>, assertions never exercised: <m>` (a single group does not reach every assertion) and
the log carries `SIM-BRANCH: synthesis` or `SIM-BRANCH: metastable seed=<n>`. Simulator: Verilator 5.054 (`--binary --timing`).
The scripts build and run the test groups A to L separately (`--group=<X>`), `PAR` of them at the same time (default 4); `GRPS="A B"` selects groups. A build
with all groups is one C++ file of 23 MB, whose compilation was stopped after 35 minutes. The builds stay in `build/` (about 160 MB each, 19 GB for the target regress) until `make -f verificationMakefile clean`.

## Files

| Path | Content |
|---|---|
| `legacy_tb/tb_i2s.sv` | top: clocks, DUT, APB requester, two serial devices, scoreboard, DMA checks, report |
| `legacy_tb/i2s_apb_chk.sv` | 22 APB protocol and register-access assertions (IHI0024D clauses) |
| `legacy_tb/i2s_dev.sv` | serial device model (master or slave, capture or source) with 8 serial assertions |
| `legacy_tb/i2s_scn.svh`, `legacy_tb/i2s_tests.svh`, `legacy_tb/i2s_feat.svh`, `legacy_tb/i2s_wf.svh` | scenario tasks, TEST-001 to TEST-023, the feature tests TEST-024 to TEST-037, the waveform scenarios |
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
parameter sets (`verificationillegal.sh`); TEST-037 dead clock recovery (passes on version 1.0 too). To run the suite on version 1.0, add
`+define+BASE_V10` and `--rtl=<folder of version 1.0>`.

## Seeds, branches and configurations (version 1.1, 2026-12-23)

| Run | Result |
|---|---|
| default build, metastability seeds 1, 2, 3 | PASS, 6184 checks, 0 failed, 0 assertion failures (36 runs) |
| default build, synthesis branch | PASS, 2023 checks, 0 failed, 0 assertion failures (12 runs) |
| `lines2` | PASS, 2766 checks, 0 failed, 0 assertion failures (12 runs) |
| `dual` | PASS, 4470 checks, 0 failed, 0 assertion failures (12 runs) |
| `off` | PASS, 1715 checks, 0 failed, 0 assertion failures (12 runs) |
| `mic` | PASS, 1745 checks, 0 failed, 0 assertion failures (12 runs) |
| `min` | PASS, 951 checks, 0 failed, 0 assertion failures (12 runs) |
| `rxonly` | PASS, 1047 checks, 0 failed, 0 assertion failures (12 runs) |
| `txonly` | PASS, 1150 checks, 0 failed, 0 assertion failures (12 runs) |
| `sync3` | PASS, 2023 checks, 0 failed, 0 assertion failures (12 runs) |

Built in 12 groups.

## Seeds, branches and configurations (version 1.0)

| Run | Result |
|---|---|
| full build, synthesis branch (`logs/cdc/synthesis.log`) | PASS, 0 failures, 0 assertions never exercised |
| full build, metastability model seeds 1, 2, 3 (`logs/cdc/metastable_seed*.log`) | PASS, PASS, PASS |
| matrix `lines2` (2 lines, depth 8), `dual` (4 lines, depth 64), `mic` (no TX, 4 lines), `min` (minimum build), `rxonly`, `txonly`, `sync3` (synchronizer depth 3) | PASS on every build (`logs/summary.txt`), each with 0 failures and 0 assertions never exercised |

`vlsit_sim_evidence.py check ../spec/VLSIT_APB_I2S_HDS.md waveforms_sim --logs logs/cdc`: 0 errors (17 warnings, one per DIFFERENT waveform).

## Waveform evidence

Version 1.1: `verificationrun_wf.sh` simulates 21 scenarios and compares every figure of the specification with its simulated window: 21 of 21 match.
WF-006 and WF-009 were redrawn because the behavior changed, WF-018 to WF-021 are new, and the other 15 figures of version 1.0 matched without a change.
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

No coverage run was made for version 1.1. Version 1.0: see `logs/coverage_report.md` (status `baseline_only`: no target was set). Metrics: line, branch and toggle (Verilator records branch points with the
line instrumentation; it has no separate condition metric). Scope: the DUT own RTL, the generated CSR, the reused library and the testbench are reported
separately; the figures of the DUT own RTL are in the table of that file and are not copied here.

## Injected bugs (mutation, version 1.1, 2026-12-23)

38 copies of the RTL with one bug each (`mutate.py list`), each run with the test group of its function: 37 caught. M08 (DMA request raised while acknowledged) is not caught; it is equivalent as long as the DMA controller follows the handshake. The first round also missed M24, M18 in the group chosen for it, and M31: for M24 TEST-027 was extended by an error in the middle of a frame larger than the FIFO, M18 is caught by TEST-027, and M31 needs more than one data line and is caught in the `lines2` build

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
| F-2 | synchronizer depth 3: a slave at ratio 8 receives data after the device sampling edge | cause: TBD-001 (minimum ratio versus depth); not a bug | test uses ratio 12 for depth > 2; TBD-001 stays open |
| F-3 | two RTL defects found by the testbench: false frame sync error just after a window open, and a missed early frame sync edge before the window open tick | cause: RTL (`m_vlsit_i2s_frame.sv`, flop `reg_win_open_d`, `reg_act_seen`) | fixed, passes on 3 seeds |
| F-4 | APB-19 recommendation not met: PSLVERR stays high until the next SETUP (12 cycles per run) | cause: generated CSR (generator DEV-001) | recommendation only; figure WF-002 differs |
| F-5 | waveform figures differed from the RTL (see waveform evidence) | cause: figures | figures redrawn from the RTL on 2026-11-21 |
| F-6 | with the version 1.0 testbench, SER-01 fails in the `min` build at a slave clock ratio of 8 | cause: checker limit of 30 ns; the random synchronizer delay gives 30.5 ns, the data are sampled at 40 ns; the RTL behaves the same in version 1.0 | checker limit raised to 35 ns (half a master clock before the sampling edge); the minimum ratio stays open (TBD-001) |
| F-7 | the first frame of a master with divider 1, inverted bit clock and active-low frame sync is missed by a receiver | cause: RTL, the same on version 1.0 (BUG-009 of `rtl_ip_report.md`) | accepted limitation (user decision of 2026-12-23); TEST-033 compares this case from the second frame |

## Not verified

TEST-023 service-latency sweep and performance (PERF) targets; formal proof; CDC and RDC tool runs (only the simulation branches); synthesis and timing;
gate-level simulation; coverage target (none set); a slave with a bit clock slower than the minimum ratio; I2S formats other than Philips have no standard
in the converted collection (only the specification text and the databook-derived rules).
