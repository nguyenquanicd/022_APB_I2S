# Generated CSR block

Do not edit these files by hand (rule R-073). Change the workbook and run `vlsit_csr_generate.py generate` again (R-074).

| Item | Value |
|---|---|
| Generator | CSR_Generation.py (project APB-CSR-Generator), SHA-256 6511d932875fcdebbe9050e8f07de87a2c7c0aa6a01c8567a6cf39f10b523dcd, option --vlsit-style |
| Generator commit | not recorded: version 3.7 was used from a copy without Git history; the SHA-256 above identifies it |
| Workbook | spec/I2S_CSR.xlsx |
| Workbook SHA-256 | 94ccca6d672901e3d7604c4c940ea0e9eb84e8c003387df2eb11bee787271114 (2026-12-28: only the text of the two `fmt` fields changed; a new generation gives the same RTL code, so the files below were kept) |
| Sheet | CSR |
| Module | m_vlsit_csr_i2s |
| Synchronizer module | m_vlsit_csr_sync (the generator calls it m_csr_sync; renamed for the m_vlsit_ prefix) |
| Generator version | 3.7 |
| PARA_ASYNCHRONOUS default | 0 (register clock = i_clk_apb) |
| Registers | 30 |
| Generated | 2026-12-23 |
| Ports | 182 (all connected in the top module) |

| File | SHA-256 |
|---|---|
| m_vlsit_csr_i2s.sv | 1f299a3e7515b69a1b6eca4d4b02e5c26741e4e6e9ce24c8760e366f7ce04340 |
| m_vlsit_csr_sync.sv | 89ddaa268b70973e1dd79e037ba386a3cae7d7d81a78250816a1da08c29ee218 |
