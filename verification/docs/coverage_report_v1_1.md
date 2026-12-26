# Code coverage (Verilator, --coverage-line --coverage-toggle, merged over the 42 runs of 2026-12-26, plan version 5)

Status: `baseline_only` (no target was set by the designer). Metrics: line, branch and toggle; Verilator records branch points with the line instrumentation (they are part of the line column) and has no separate condition metric. Toggle counts each rising and falling transition of a bit as one point.

| Scope | Line | Branch | Toggle |
|---|---|---|---|
| DUT own RTL (rtl/*.sv) | 482 / 485 = 99.4% | n/a | 7484 / 9250 = 80.9% |
| generated CSR (APB-CSR-Generator) | 160 / 160 = 100.0% | n/a | 2837 / 4878 = 58.2% |
| reused library (000_Common, 001, 010) | 181 / 197 = 91.9% | n/a | 4285 / 6606 = 64.9% |
| testbench | 1249 / 1664 = 75.1% | n/a | 909 / 1666 = 54.6% |

DUT own RTL, a point counted once and covered when any instance reaches it: line 349 / 351 = 99.4%, toggle 6475 / 7854 = 82.4%.

## Per file of the DUT own RTL

| File | Line | Branch | Toggle |
|---|---|---|---|
| m_vlsit_apb_i2s_top.sv | n/a | n/a | 1825 / 2410 = 75.7% |
| m_vlsit_i2s_cfgsync.sv | 26 / 26 = 100.0% | n/a | 1038 / 1238 = 83.8% |
| m_vlsit_i2s_dmahs.sv | 20 / 21 = 95.2% | n/a | 30 / 30 = 100.0% |
| m_vlsit_i2s_frame.sv | 266 / 268 = 99.3% | n/a | 2114 / 2792 = 75.7% |
| m_vlsit_i2s_irq.sv | 6 / 6 = 100.0% | n/a | 197 / 208 = 94.7% |
| m_vlsit_i2s_regctl.sv | 61 / 61 = 100.0% | n/a | 370 / 546 = 67.8% |
| m_vlsit_i2s_rxdes.sv | 25 / 25 = 100.0% | n/a | 674 / 740 = 91.1% |
| m_vlsit_i2s_rxfifo.sv | 34 / 34 = 100.0% | n/a | 370 / 392 = 94.4% |
| m_vlsit_i2s_txfifo.sv | 31 / 31 = 100.0% | n/a | 340 / 364 = 93.4% |
| m_vlsit_i2s_txser.sv | 13 / 13 = 100.0% | n/a | 526 / 530 = 99.2% |

## Uncovered line and branch points of the DUT own RTL

- `m_vlsit_i2s_dmahs.sv`: 70(l)
- `m_vlsit_i2s_frame.sv`: 687(l)
