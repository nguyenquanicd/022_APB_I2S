# apb_i2s - Bug Report - rdc_review

| Item | Value |
|---|---|
| Document | `bug_report/vlsit_apb_i2s_rdc_review.md` |
| IP | apb_i2s |
| Top module and RTL baseline | <top module, commit or hash> |
| Version | 1 |
| Date | 2026-12-30 |
| Author | <name, or AI agent and model version> |
| Evidence documents | <review report, run records, specification> |

**How to read this report.** It holds the bugs found by the step `rdc_review`. Each bug has one table and appears in no other step report. The overall report in the `spec/` folder lists the bugs of all steps with their history. The author fills the analysis rows, writes `Pending` in `Engineer Confirmation` and leaves `Engineer`, `Date` and `Resolution` empty; only the engineer who decides fills them.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Fix SDC`, `Fix setup`, `Update document`, `Waive`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Constraint defect`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-024 | False events after a reset of one domain are not specified and the recovery is not tested | Medium | Specification defect | Update document | Update document | Closed |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 1 |
| Critical | 0 |
| High | 0 |
| Medium | 1 |
| Low | 0 |
| Pending confirmation | 0 |
| Engineer confirmed | 1 |
| Closed | 1 |

## 3. Bugs

### BUG-024 False events after a reset of one domain are not specified and the recovery is not tested

| Field | Value |
|---|---|
| ID | BUG-024 |
| Title | False events after a reset of one domain are not specified and the recovery is not tested |
| Source ID | review/rdc_2026-12-30/vlsit_rdc_2026-12-30.md#F-01, review/rdc_2026-12-30/RDC_REVIEW_m_vlsit_apb_i2s_top.md#G-01 |
| Found on | 2026-12-30 |
| Level | review |
| Found by | RDC review of 2026-12-30 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | `work/data/rdc1/onesided.txt:3`, simulation of the event synchronizer alone |
| Reproduction | One event in each direction, then a reset of one domain alone |
| Symptom | The other domain sees one more event, which no source has sent. In the IP this sets an interrupt cause or starts a flush |
| Expected | Section 7 of the specification names only the FIFO pointers as inconsistent after a reset of one domain. TEST-021 of the test plan lists a reset in one or both domains, but the implemented test sweeps only the clock ratio |
| Root-cause analysis | `m_vlsit_event_sync` keeps one toggle in each domain (`rtl/m_vlsit_i2s_cfgsync.sv:349` and `rtl/m_vlsit_i2s_cfgsync.sv:367`). A reset clears one of them, and the receiver sees the change as an event. The global soft reset keeps the raw interrupt causes (REQ-FUNC-025), so a false cause stays until software clears it |
| Evidence | Printed event counts of the simulation; with both resets together there is no false event |
| Classification | Specification defect |
| Confidence | FACT |
| Severity | Medium: a false interrupt cause and a recovery path that no test covers, only when the SoC resets one domain alone |
| Proposed action | Update document: section 7 names the false events and the clearing of the causes after the global soft reset. Add a test of a one-domain reset, the global soft reset, the clearing of the causes and normal traffic |
| Conclusion | The structure is correct for resets that are asserted together. The author recommends the text and the test, without a change of the RTL. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan (user, in chat) |
| Date | 2026-12-30 |
| Resolution | `spec/VLSIT_APB_I2S_HDS.md` version 0.2, revision of 2026-12-30, section 7.2: false events and recovery. TEST-064 passes on all ten builds (`work/logs/t064f`), and the injected bug M76 makes it fail (`work/logs/t064m/M76_O_s1.log`). The test also sweeps the reset over 80 instants of a pending flush, with both values of the request toggle: the global soft reset always ends. The RTL is not changed |
| Status | Closed |

## 4. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix.
- `Fix SDC`, `Fix setup`: the bug closes when the Resolution names the commit and the run or report that is clean after the change.
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Waive`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it.
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.
