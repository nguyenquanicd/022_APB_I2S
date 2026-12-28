# Code coverage (Verilator, --coverage-line --coverage-toggle, merged over the 48 runs of 2026-12-27 and 2026-12-28, groups A to P, plan version 8)

Status: `baseline_only` (no target was set by the designer). Metrics: line, branch and toggle; Verilator records branch points with the line instrumentation (they are part of the line column) and has no separate condition metric. Toggle counts each rising and falling transition of a bit as one point.

| Scope | Line | Branch | Toggle |
|---|---|---|---|
| DUT own RTL (rtl/*.sv) | 497 / 500 = 99.4% | n/a | 7592 / 9324 = 81.4% |
| generated CSR (APB-CSR-Generator) | 160 / 160 = 100.0% | n/a | 2853 / 4878 = 58.5% |
| reused library (000_Common, 001, 010) | 181 / 197 = 91.9% | n/a | 4315 / 6606 = 65.3% |
| testbench | 1839 / 2524 = 72.9% | n/a | 3600 / 6016 = 59.8% |

DUT own RTL, a point counted once and covered when any instance reaches it: line 364 / 366 = 99.5%, toggle 6573 / 7930 = 82.9%.

## Per file of the DUT own RTL

| File | Line | Branch | Toggle |
|---|---|---|---|
| m_vlsit_apb_i2s_top.sv | n/a | n/a | 1837 / 2410 = 76.2% |
| m_vlsit_i2s_cfgsync.sv | 26 / 26 = 100.0% | n/a | 1050 / 1238 = 84.8% |
| m_vlsit_i2s_dmahs.sv | 20 / 21 = 95.2% | n/a | 30 / 30 = 100.0% |
| m_vlsit_i2s_frame.sv | 266 / 268 = 99.3% | n/a | 2128 / 2788 = 76.3% |
| m_vlsit_i2s_irq.sv | 6 / 6 = 100.0% | n/a | 197 / 208 = 94.7% |
| m_vlsit_i2s_regctl.sv | 67 / 67 = 100.0% | n/a | 372 / 556 = 66.9% |
| m_vlsit_i2s_rxdes.sv | 25 / 25 = 100.0% | n/a | 674 / 740 = 91.1% |
| m_vlsit_i2s_rxfifo.sv | 40 / 40 = 100.0% | n/a | 408 / 430 = 94.9% |
| m_vlsit_i2s_txfifo.sv | 34 / 34 = 100.0% | n/a | 370 / 394 = 93.9% |
| m_vlsit_i2s_txser.sv | 13 / 13 = 100.0% | n/a | 526 / 530 = 99.2% |

## Uncovered line and branch points of the DUT own RTL

- `m_vlsit_i2s_dmahs.sv`: 70(l)
- `m_vlsit_i2s_frame.sv`: 685(l)
