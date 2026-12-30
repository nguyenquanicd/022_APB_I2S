# apb_i2s - Bug Report - cdc_review

| Item | Value |
|---|---|
| Document | `bug_report/vlsit_apb_i2s_cdc_review.md` |
| IP | apb_i2s |
| Top module and RTL baseline | <top module, commit or hash> |
| Version | 1 |
| Date | 2026-12-30 |
| Author | <name, or AI agent and model version> |
| Evidence documents | <review report, run records, specification> |

**How to read this report.** It holds the bugs found by the step `cdc_review`. Each bug has one table and appears in no other step report. The overall report in the `spec/` folder lists the bugs of all steps with their history. The author fills the analysis rows, writes `Pending` in `Engineer Confirmation` and leaves `Engineer`, `Date` and `Resolution` empty; only the engineer who decides fills them.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Fix SDC`, `Fix setup`, `Update document`, `Waive`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Constraint defect`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-022 | REQ-CDC-003 and ASM-017 disagree about the stages of the event crossings | Medium | Specification defect | Update document | Update document | Closed |
| BUG-023 | The delay limit of the clock crossings includes the clock latencies | Low | Constraint defect | Fix SDC | Fix SDC | Closed |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 2 |
| Critical | 0 |
| High | 0 |
| Medium | 1 |
| Low | 1 |
| Pending confirmation | 0 |
| Engineer confirmed | 2 |
| Closed | 2 |

## 3. Bugs

### BUG-022 REQ-CDC-003 and ASM-017 disagree about the stages of the event crossings

| Field | Value |
|---|---|
| ID | BUG-022 |
| Title | REQ-CDC-003 and ASM-017 disagree about the stages of the event crossings |
| Source ID | review/cdc_2026-12-30/vlsit_cdc_2026-12-30.md#F-01 |
| Found on | 2026-12-30 |
| Level | review |
| Found by | CDC review of 2026-12-30 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Build with `PARA_I2S_SYNC_DEPTH` = 3 and read the netlist: the event crossings keep two stages |
| Symptom | The event crossings have two synchronizer stages in every build |
| Expected | REQ-CDC-003: events and flags cross through synchronizers of `PARA_I2S_SYNC_DEPTH` stages. ASM-017: the event crossings always use the two-stage event synchronizer |
| Root-cause analysis | `rtl/m_vlsit_i2s_cfgsync.sv:348`, `rtl/m_vlsit_i2s_cfgsync.sv:366` and `rtl/m_vlsit_i2s_rxfifo.sv:270` pass the constant 2. The library cell `m_vlsit_event_sync` has no option with three stages. The two statements of the specification were written at different times and were not aligned |
| Evidence | Flattened netlist of the build with 3 stages, crossings X-10, X-20 and X-21 of the CDC review |
| Classification | Specification defect |
| Confidence | FACT |
| Severity | Medium: at 600 MHz the event bits have a higher metastability failure rate than the other crossings; audio data is not affected |
| Proposed action | Update document: REQ-CDC-003 names the events as the exception and refers to ASM-017. A third stage would need a change of the shared library cell and an RTL plan of its own; decide it with the metastability data of the library |
| Conclusion | The RTL follows ASM-017, the requirement text does not. The author recommends the change of the text. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan (user, in chat) |
| Date | 2026-12-30 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, revision of 2026-12-30: REQ-CDC-003 and ASM-017. The RTL is not changed |
| Status | Closed |

### BUG-023 The delay limit of the clock crossings includes the clock latencies

| Field | Value |
|---|---|
| ID | BUG-023 |
| Title | The delay limit of the clock crossings includes the clock latencies |
| Source ID | review/cdc_2026-12-30/vlsit_cdc_2026-12-30.md#F-02 |
| Found on | 2026-12-30 |
| Level | review |
| Found by | CDC review of 2026-12-30 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Read `sdc/i2s_clocks.sdc` in a timing tool with propagated clocks of different latency |
| Symptom | The delay limit of a crossing changes by the difference of the two clock latencies |
| Expected | EXC-002 and EXC-003 of section 17.1.3: the limit bounds the skew of the Gray counts and of the bundles, so it must apply to the path alone |
| Root-cause analysis | `sdc/i2s_clocks.sdc:38` and `sdc/i2s_clocks.sdc:39` use `set_max_delay` without `-ignore_clock_latency` |
| Evidence | The two commands; before layout, with ideal clocks, both forms give the same result |
| Classification | Constraint defect |
| Confidence | INFERENCE |
| Severity | Low: visible only after clock tree synthesis, as a false violation or a limit that is too loose |
| Proposed action | Fix SDC: add `-ignore_clock_latency` to both commands and read the file in OpenSTA before and after with two different clock latencies |
| Conclusion | The limit should not depend on the clock trees. The author recommends the change of the two commands. |
| Engineer Confirmation | Fix SDC |
| Engineer | Nguyen Quan (user, in chat) |
| Date | 2026-12-30 |
| Resolution | `-ignore_clock_latency` is in both commands and in EXC-002 and EXC-003. Test in OpenSTA with clock latencies of 0.9 ns and 0.2 ns, `work/logs/xdc/sta_latency.txt`: before, the slack of the crossing is wrong by the latency difference of 0.70 ns (0.81 ns); after, the limit applies to the path alone (1.51 ns). Closed with the commit of plan versions 9 to 11, 2026-12-30 |
| Status | Closed |

## 4. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix.
- `Fix SDC`, `Fix setup`: the bug closes when the Resolution names the commit and the run or report that is clean after the change.
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Waive`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it.
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.
