# Code coverage (Verilator, --coverage-line --coverage-toggle, merged over the runs of logs/cov)

Status: `baseline_only` (no target was set by the designer). Metrics: line, branch and toggle; Verilator records branch points with the line instrumentation (they are part of the line column) and has no separate condition metric. Toggle counts each rising and falling transition of a bit as one point.

| Scope | Line | Branch | Toggle |
|---|---|---|---|
| DUT own RTL (rtl/*.sv) | 462 / 465 = 99.4% | n/a | 7454 / 9372 = 79.5% |
| generated CSR (APB-CSR-Generator) | 160 / 160 = 100.0% | n/a | 2829 / 4878 = 58.0% |
| reused library (000_Common, 001, 010) | 181 / 197 = 91.9% | n/a | 4283 / 6620 = 64.7% |
| testbench | 1096 / 1622 = 67.6% | n/a | 907 / 1662 = 54.6% |

DUT own RTL, a point counted once and covered when any instance reaches it: line 329 / 331 = 99.4%, toggle 6449 / 7976 = 80.9%.

## Per file of the DUT own RTL

| File | Line | Branch | Toggle |
|---|---|---|---|
| m_vlsit_apb_i2s_top.sv | n/a | n/a | 1819 / 2408 = 75.5% |
| m_vlsit_i2s_cfgsync.sv | 26 / 26 = 100.0% | n/a | 1038 / 1238 = 83.8% |
| m_vlsit_i2s_dmahs.sv | 20 / 21 = 95.2% | n/a | 30 / 30 = 100.0% |
| m_vlsit_i2s_frame.sv | 266 / 268 = 99.3% | n/a | 2110 / 2792 = 75.6% |
| m_vlsit_i2s_irq.sv | 6 / 6 = 100.0% | n/a | 197 / 208 = 94.7% |
| m_vlsit_i2s_regctl.sv | 61 / 61 = 100.0% | n/a | 370 / 546 = 67.8% |
| m_vlsit_i2s_rxdes.sv | 25 / 25 = 100.0% | n/a | 674 / 740 = 91.1% |
| m_vlsit_i2s_rxfifo.sv | 24 / 24 = 100.0% | n/a | 346 / 440 = 78.6% |
| m_vlsit_i2s_txfifo.sv | 21 / 21 = 100.0% | n/a | 344 / 440 = 78.2% |
| m_vlsit_i2s_txser.sv | 13 / 13 = 100.0% | n/a | 526 / 530 = 99.2% |

## Uncovered line and branch points of the DUT own RTL

- `m_vlsit_i2s_dmahs.sv`: 70(l)
- `m_vlsit_i2s_frame.sv`: 685(l)

Note: group J was run again with TEST-047 (2026-12-26), the other groups were not. The testbench row therefore counts the lines of two versions of the testbench and is too low; the rows of the design are not affected.
